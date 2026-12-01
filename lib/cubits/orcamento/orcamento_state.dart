import '../../repositories/orcamento_repository.dart';

abstract class OrcamentoState {}

class OrcamentoInitial extends OrcamentoState {}

class OrcamentoLoading extends OrcamentoState {}

class OrcamentoLoaded extends OrcamentoState {
  final List<OrcamentoResumo> orcamentos;

  OrcamentoLoaded(this.orcamentos);
}

class OrcamentoEmpty extends OrcamentoState {}

class OrcamentoError extends OrcamentoState {
  final String mensagem;

  OrcamentoError(this.mensagem);
}

class OrcamentoSuccess extends OrcamentoState {
  final String mensagem;

  OrcamentoSuccess(this.mensagem);
}