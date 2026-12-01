import '../../repositories/transacao_repository.dart';

abstract class TransacaoState {}

class TransacaoInitial extends TransacaoState {}

class TransacaoLoading extends TransacaoState {}

class TransacaoLoaded extends TransacaoState {
  final List<TransacaoResumo> transacoes;

  TransacaoLoaded(this.transacoes);
}

class TransacaoEmpty extends TransacaoState {}

class TransacaoError extends TransacaoState {
  final String mensagem;

  TransacaoError(this.mensagem);
}

class TransacaoSuccess extends TransacaoState {
  final String mensagem;

  TransacaoSuccess(this.mensagem);
}