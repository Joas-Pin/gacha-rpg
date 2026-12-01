extends RefCounted
const Progression = preload("res://progression.gd")
const LESSONS = [
	{"title":"Formação","text":"Quatro heróis lutam juntos. Guardiões na frente recebem bônus de defesa; magos e suportes na retaguarda recebem bônus de ataque. Assassinos miram a retaguarda."},
	{"title":"Combate automático","text":"A velocidade define a ordem de ação. Energia cheia ativa Ultimate automaticamente. Experimente o treino isolado abaixo, sem alterar seu progresso."},
	{"title":"Evolução","text":"Use ouro para treinar heróis e melhorar equipamentos. Se uma fase estiver difícil, revise sua formação. Relíquias são liberadas ao avançar."},
	{"title":"Portal e objetivos","text":"Cristais são obtidos na campanha e permitem invocar. Missões e conquistas oferecem recompensas gratuitas. Não há compras."}
]
static func next_goal(profile) -> Dictionary:
	if profile.cleared == 0:
		return {"id":"first_win","text":"Objetivo: conquiste sua primeira vitória na campanha."}
	if profile.daily_day != Progression.day() or int(profile.daily_counts.get("upgrades",0)) == 0:
		return {"id":"upgrade","text":"Objetivo sugerido: evolua um herói e confira as missões."}
	if profile.cleared < 12:
		return {"id":"campaign","text":"Objetivo: avance para a fase %02d." % profile.stage}
	return {"id":"endgame","text":"Objetivo: explore os desafios da constelação."}
static func error_message(code: String) -> String:
	match code:
		"client_update_required": return "Atualize o Astral para a versão aceita pela beta."
		"beta_maintenance": return "Beta em manutenção. Tente mais tarde."
		"beta_invite_required": return "Informe um convite válido e confirme o aviso de privacidade."
		"beta_invite_invalid": return "Convite indisponível. Solicite outro ao operador."
		"beta_access_denied": return "Acesso à beta indisponível. Contate o operador."
		"feature_disabled": return "Funcionalidade temporariamente desativada."
		"invalid_credentials": return "Usuário, senha ou código inválido."
		"unauthorized": return "Sessão inválida. Entre novamente."
		"network_error": return "Conexão interrompida. Verifique a rede."
		"rate_limited": return "Muitas solicitações. Aguarde antes de repetir."
		_: return "Falha: " + code
