import '../../core/database/app_database.dart';

abstract class CategoriaState {}

class CategoriaInitial extends CategoriaState {}

class CategoriaLoading extends CategoriaState {}

class CategoriaLoaded extends CategoriaState {
  final List<Categoria> categorias;

  CategoriaLoaded(this.categorias);
}

class CategoriaEmpty extends CategoriaState {}

class CategoriaError extends CategoriaState {
  final String mensagem;

  CategoriaError(this.mensagem);
}

class CategoriaSuccess extends CategoriaState {
  final String mensagem;

  CategoriaSuccess(this.mensagem);
}