import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/database/app_database.dart';
import '../../repositories/transacao_repository.dart';
import 'transacao_state.dart';

class TransacaoCubit extends Cubit<TransacaoState> {
  final TransacaoRepository repository;

  StreamSubscription<List<TransacaoResumo>>?
      _subscription;

  List<TransacaoResumo> _transacoes = [];

  bool _ocupado = false;

  TransacaoCubit(this.repository)
      : super(TransacaoInitial());

  List<TransacaoResumo> get transacoes =>
      List.unmodifiable(_transacoes);

  void _exibirLista() {
    if (isClosed) return;

    if (_transacoes.isEmpty) {
      emit(TransacaoEmpty());
    } else {
      emit(TransacaoLoaded(_transacoes));
    }
  }

  Future<void> carregar() async {
    if (isClosed) return;

    emit(TransacaoLoading());

    await _subscription?.cancel();

    if (isClosed) return;

    _subscription =
        repository.observarTransacoes().listen(
      (dados) {
        _transacoes = dados;

        if (!_ocupado) {
          _exibirLista();
        }
      },
      onError: (Object erro) {
        if (!isClosed) {
          emit(TransacaoError(erro.toString()));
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

    emit(TransacaoLoading());

    try {
      await operacao();

      if (isClosed) return;

      emit(TransacaoSuccess(mensagem));

      _ocupado = false;

      await carregar();
    } catch (erro) {
      if (!isClosed) {
        emit(TransacaoError(erro.toString()));
      }
    } finally {
      _ocupado = false;
    }
  }

  Future<void> criar({
    required String categoriaId,
    required String carteiraId,
    required int valor,
    required DateTime data,
    required String descricao,
    String? comprovanteUrl,
  }) {
    return _executar(
      () => repository.criar(
        categoriaId: categoriaId,
        carteiraId: carteiraId,
        valor: valor,
        data: data,
        descricao: descricao,
        comprovanteUrl: comprovanteUrl,
      ),
      'Transação cadastrada com sucesso!',
    );
  }

  Future<void> atualizar({
    required Transacao transacao,
    required String categoriaId,
    required String carteiraId,
    required int valor,
    required DateTime data,
    required String descricao,
    String? comprovanteUrl,
  }) {
    return _executar(
      () => repository.atualizar(
        transacao: transacao,
        categoriaId: categoriaId,
        carteiraId: carteiraId,
        valor: valor,
        data: data,
        descricao: descricao,
        comprovanteUrl: comprovanteUrl,
      ),
      'Transação atualizada com sucesso!',
    );
  }

  Future<void> excluir(Transacao transacao) {
    return _executar(
      () => repository.excluir(transacao),
      'Transação excluída com sucesso!',
    );
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();

    return super.close();
  }
}