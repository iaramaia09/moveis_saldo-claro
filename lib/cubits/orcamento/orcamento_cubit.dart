import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/database/app_database.dart';
import '../../repositories/orcamento_repository.dart';
import 'orcamento_state.dart';

class OrcamentoCubit extends Cubit<OrcamentoState> {
  final OrcamentoRepository repository;

  StreamSubscription<List<OrcamentoResumo>>? _subscription;

  List<OrcamentoResumo> _orcamentos = [];

  bool _ocupado = false;

  OrcamentoCubit(this.repository)
      : super(OrcamentoInitial());

  List<OrcamentoResumo> get orcamentos =>
      List.unmodifiable(_orcamentos);

  void _exibirLista() {
    if (isClosed) return;

    if (_orcamentos.isEmpty) {
      emit(OrcamentoEmpty());
    } else {
      emit(OrcamentoLoaded(_orcamentos));
    }
  }

  Future<void> carregar() async {
    if (isClosed) return;

    emit(OrcamentoLoading());

    await _subscription?.cancel();

    if (isClosed) return;

    _subscription = repository.observarOrcamentos().listen(
      (dados) {
        _orcamentos = dados;

        if (!_ocupado) {
          _exibirLista();
        }
      },
      onError: (Object erro) {
        if (!isClosed) {
          emit(OrcamentoError(erro.toString()));
        }
      },
    );
  }

  Future<void> _executar(
    Future<void> Function() operacao,
    String mensagem,
  ) async {
    if (_ocupado || isClosed) return;

    _ocupado = true;
    emit(OrcamentoLoading());

    try {
      await operacao();

      if (isClosed) return;

      emit(OrcamentoSuccess(mensagem));

      _ocupado = false;

      await carregar();
    } catch (erro) {
      if (!isClosed) {
        emit(OrcamentoError(erro.toString()));
      }
    } finally {
      _ocupado = false;
    }
  }

  Future<void> criar({required String categoriaId, required int valorLimite, required String mesReferencia}) => _executar(() => repository.criar(categoriaId: categoriaId, valorLimite: valorLimite, mesReferencia: mesReferencia), 'Orçamento cadastrado!');
  Future<void> atualizar(Orcamento o, int limite) => _executar(() => repository.atualizar(o, limite), 'Orçamento atualizado!');
  Future<void> excluir(Orcamento o) => _executar(() => repository.excluir(o), 'Orçamento excluído!');

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}