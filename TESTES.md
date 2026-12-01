# Roteiro de validação antes da entrega

Use contas fictícias e não use dados financeiros pessoais em máquina institucional.

| Teste | Resultado esperado |
|---|---|
| Criar, listar, editar e excluir categoria | Agrupamento por receita/despesa; tipo imutável; nome obrigatório |
| Criar, listar, editar e excluir carteira | Saldo inicial persistente, valor em centavos |
| Criar, listar, editar e excluir transação | Valor positivo, categoria/carteira válidas, data e descrição; confirmação ao excluir |
| Filtrar extrato por tipo, período, categoria e carteira | Lista correspondente; limpar filtros restaura lista |
| Saldo inicial R$ 1.000; receita R$ 200; despesa R$ 400 | Saldo final R$ 800 |
| Criar limite R$ 500 na categoria da despesa de R$ 400 | 80% consumido, saldo disponível R$ 100 |
| Editar despesa para R$ 500 e depois excluir | Consumo 100%, depois 0%; carteira acompanha |
| Criar limite duplicado na mesma categoria/mês | Operação rejeitada; tentar novamente |
| Excluir categoria/carteira com transação | Operação rejeitada |
| Excluir categoria sem transações, mas com orçamento | Orçamento excluído logicamente também |
| Câmera e galeria no Android | Anexar, visualizar, substituir e remover comprovante |
| Sem internet, aumentar gasto de 79% para 80% e depois 100% | Alertas locais, mesmo offline; no Chrome aviso visual |
| Fechar e reabrir na mesma origem/perfil | Dados persistem |
| Login A; desligar conexão; criar/editar/excluir dados | Operações locais continuam; pendências no ícone da nuvem |
| Reconectar com a conta A | Pendências zeram; verificar registros no Table Editor |
| Entrar como A em outro navegador/dispositivo | Dados remotos são recebidos; comprovante abre online e depois offline |
| Editar a mesma transação em A e segundo dispositivo, com horários diferentes | Versão mais recente prevalece após sincronizar ambos |
| Sair e entrar como B | Dados de A não aparecem; RLS e Storage não permitem acesso cruzado |
| Registrar falha de rede e tentar novamente | Erro visível; alterações locais mantidas |

Nenhuma linha desta tabela é uma declaração de que o teste já foi executado. Marque os resultados na sua máquina antes da entrega.
