import '../../repositories/carteira_repository.dart';

abstract class CarteiraState {}

class CarteiraInitial extends CarteiraState {}

class CarteiraLoading extends CarteiraState {}

class CarteiraLoaded extends CarteiraState {
  final List<CarteiraResumo> carteiras;

  CarteiraLoaded(this.carteiras);
}

class CarteiraEmpty extends CarteiraState {}

class CarteiraError extends CarteiraState {
  final String mensagem;

  CarteiraError(this.mensagem);
}

class CarteiraSuccess extends CarteiraState {
  final String mensagem;

  CarteiraSuccess(this.mensagem);
}