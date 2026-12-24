class_name Messages
extends RefCounted
## Portuguese text for every code sent by the server or the connection.
## A Rust test (crates/protocol/tests/translations.rs) fails if a code is missing here.

const BY_CODE: Dictionary[String, String] = {
	# Connection and hosted server
	"invalid_address": "Endereço inválido. Use o formato 10.42.0.8:40240.",
	"unreachable": "Ninguém respondeu nesse endereço. Confira a rede virtual, a porta e o firewall do anfitrião.",
	"connection_lost": "A conexão caiu.",
	"garbled_connection": "Quem respondeu nesse endereço não é uma sala do jogo.",
	"server_failed": "Não foi possível abrir a sala neste computador. Reinstale o jogo se continuar.",
	"server_already_running": "A sala anterior ainda está fechando. Tente de novo em instantes.",
	# Room
	"incompatible_protocol": "Versões diferentes do jogo. Todos precisam instalar a mesma versão.",
	"wrong_password": "Senha incorreta.",
	"room_full": "A sala está lotada.",
	"match_in_progress": "A partida já começou. Só quem estava nela pode voltar.",
	"invalid_name": "Use um nome de 1 a 16 letras, números, espaços ou _ - .",
	"name_taken": "Alguém na sala já usa esse nome.",
	"unknown_session": "Essa sala não existe mais ou seu lugar foi liberado.",
	"host_only": "Só o anfitrião pode fazer isso.",
	"not_ready": "Falta alguém marcar que está pronto.",
	"not_enough_players": "São necessárias pelo menos 2 pessoas.",
	"match_paused": "A partida está pausada.",
	"no_match": "Não há partida em andamento.",
	"avatar_unavailable": "Esse personagem já foi escolhido.",
	"stale_command": "Esse comando já não vale. Tente de novo.",
	"malformed_message": "O servidor não entendeu este jogo. Confira se as versões são iguais.",
	"rate_limited": "Comandos demais em pouco tempo.",
	"session_replaced": "Seu lugar foi retomado em outra janela.",
	"room_closed": "O anfitrião encerrou a sala.",
	# Match rules
	"not_in_match": "Você não está nesta partida.",
	"out_of_match": "Quem faliu não participa mais da partida.",
	"match_finished": "A partida já terminou.",
	"not_your_turn": "Ainda não é a sua vez.",
	"wrong_phase": "Essa ação não cabe neste momento.",
	"window_open": "Há uma disputa em andamento. Espere o relógio zerar.",
	"can_still_pay": "Você ainda consegue pagar essa dívida.",
	"title_unavailable": "Uma das ruas mudou de dono.",
	"too_many_offers": "Você já tem 3 propostas abertas.",
	"unknown_negotiation": "Essa negociação já acabou.",
	"not_your_credit": "Só quem vai receber pode decidir isso.",
	"bank_never_negotiates": "O banco não perdoa nem parcela.",
	"invalid_amount": "Esse valor não serve aqui.",
	"invalid_installments": "Esse número de parcelas não é aceito.",
	"credit_denied": "O banco não empresta tudo isso para você agora.",
	"unknown_proposal": "Essa proposta não está mais de pé.",
	"no_collateral": "Essa dívida não tem garantia.",
	"mortgaged": "Essa rua está em garantia de um empréstimo.",
	"not_your_property": "Essa rua não é sua.",
	"not_a_street": "Isso só vale para ruas.",
	"missing_permit": "Falta a autorização de um vizinho do bairro.",
	"invalid_neighbor": "Essa rua não precisa autorizar nada.",
	"other_building_kind": "Essa rua já tem outro tipo de obra.",
	"max_level": "Essa obra já está no último nível.",
	"already_built": "Essa rua já recebeu obra nesta vez.",
	"no_building": "Não há obra nessa rua.",
	"invalid_goals": "Essas condições de vitória não servem para este tabuleiro.",
	"invalid_setup": "Não foi possível montar a partida.",
	"money_out_of_range": "Valor fora do limite.",
	"insufficient_funds": "Seu saldo não cobre esse valor.",
	# Offers
	"offer_to_self": "Você já é o dono dessa rua.",
	"offer_without_property": "Escolha a rua que você quer.",
	"offer_cash_both_ways": "O dinheiro só pode ir em uma direção.",
	"offer_property_both_ways": "A mesma rua está dos dois lados da proposta.",
	"offer_different_subject": "A disputa é por outra rua.",
	"offer_not_your_decision": "Essa decisão é da outra pessoa.",
	"offer_stale_version": "A proposta mudou. Leia a nova versão.",
	"offer_wrong_stage": "A negociação já passou dessa etapa.",
	"offer_window_closed": "O tempo acabou. Agora o dono decide.",
	"offer_unknown": "Essa oferta não existe mais.",
}


static func of(code: String) -> String:
	return BY_CODE.get(code, "Algo deu errado (%s)." % code)
