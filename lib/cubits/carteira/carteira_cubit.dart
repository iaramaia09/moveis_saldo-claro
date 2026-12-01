import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/database/app_database.dart';
import '../../repositories/carteira_repository.dart';
import 'carteira_state.dart';

class CarteiraCubit extends Cubit<CarteiraState> {
  final CarteiraRepository repository;

  StreamSubscription<List<CarteiraResumo>>? _subscription;

  List<CarteiraResumo> _carteiras = [];

  bool _ocupado = false;

  CarteiraCubit(this.repository)
      : super(CarteiraInitial());

  List<CarteiraResumo> get carteiras =>
      List.unmodifiable(_carteiras);

  void _exibirLista() {
    if (isClosed) return;

    if (_carteiras.isEmpty) {
      emit(CarteiraEmpty());
    } else {
      emit(CarteiraLoaded(_carteiras));
    }
  }

  Future<void> carregar() async {
    if (isClosed) return;

    emit(CarteiraLoading());

    await _subscription?.cancel();

    if (isClosed) return;

    _subscription = repository.observarCarteiras().listen(
      (dados) {
        _carteiras = dados;

        if (!_ocupado) {
          _exibirLista();
        }
      },
      onError: (Object erro) {
        if (!isClosed) {
          emit(CarteiraError(erro.toString()));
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
    emit(CarteiraLoading());

    try {
      await operacao();

      if (isClosed) return;

      emit(CarteiraSuccess(mensagem));

      _ocupado = false;

      await carregar();
    } catch (erro) {
      if (!isClosed) {
        emit(CarteiraError(erro.toString()));
      }
    } finally {
      _ocupado = false;
    }
  }

  Future<void> criar({
    required String nome,
    required String tipo,
    required int saldoInicial,
  }) {
    return _executar(
      () => repository.criar(
        nome: nome,
        tipo: tipo,
        saldoInicial: saldoInicial,
      ),
      'Carteira cadastrada com sucesso!',
    );
  }

  Future<void> atualizar({
    required Carteira carteira,
    required String nome,
    required String tipo,
    required int saldoInicial,
  }) {
    return _executar(
      () => repository.atualizar(
        carteira: carteira,
        nome: nome,
        tipo: tipo,
        saldoInicial: saldoInicial,
      ),
      'Carteira atualizada com sucesso!',
    );
  }

  Future<void> excluir(Carteira carteira) {
    return _executar(
      () => repository.excluir(carteira),
      'Carteira excluída com sucesso!',
    );
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}