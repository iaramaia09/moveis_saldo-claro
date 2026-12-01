import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/database/app_database.dart';
import '../../repositories/categoria_repository.dart';
import 'categoria_state.dart';

class CategoriaCubit extends Cubit<CategoriaState> {
  final CategoriaRepository repository;

  StreamSubscription<List<Categoria>>? _subscription;

  List<Categoria> _categorias = [];
  bool _ocupado = false;

  CategoriaCubit(this.repository)
      : super(CategoriaInitial());

  List<Categoria> get categorias =>
      List.unmodifiable(_categorias);

  void _exibirLista() {
    if (isClosed) return;

    if (_categorias.isEmpty) {
      emit(CategoriaEmpty());
    } else {
      emit(CategoriaLoaded(_categorias));
    }
  }

  Future<void> carregar() async {
    emit(CategoriaLoading());

    await _subscription?.cancel();

    _subscription = repository.observarCategorias().listen(
      (dados) {
        _categorias = dados;

        if (!_ocupado) {
          _exibirLista();
        }
      },
      onError: (Object erro) {
        if (!isClosed) {
          emit(CategoriaError(erro.toString()));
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
    emit(CategoriaLoading());

    try {
      await operacao();

      if (isClosed) return;

      emit(CategoriaSuccess(mensagem));
      _exibirLista();
    } catch (erro) {
      if (!isClosed) {
        emit(CategoriaError(erro.toString()));
      }
    } finally {
      _ocupado = false;
    }
  }

  Future<void> criar({
    required String nome,
    required String tipo,
    required String cor,
    required String icone,
  }) {
    return _executar(
      () => repository.criar(
        nome: nome,
        tipo: tipo,
        cor: cor,
        icone: icone,
      ),
      'Categoria cadastrada com sucesso!',
    );
  }

  Future<void> atualizar({
    required Categoria categoria,
    required String nome,
    required String cor,
    required String icone,
  }) {
    return _executar(
      () => repository.atualizar(
        categoria: categoria,
        nome: nome,
        cor: cor,
        icone: icone,
      ),
      'Categoria atualizada com sucesso!',
    );
  }

  Future<void> excluir(Categoria categoria) {
    return _executar(
      () => repository.excluir(categoria),
      'Categoria excluída com sucesso!',
    );
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}