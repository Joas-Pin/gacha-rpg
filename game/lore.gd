extends RefCounted
# Stage title, speaker ID, line, reply speaker ID, reply. Read-only lore.
const CHAPTERS = ["I • O Sol Partido","II • O Juramento Lunar","III • A Última Constelação"]
const STAGES = [
	["O chamado das estrelas","astra","O céu perdeu uma estrela. A luz que caiu sobre o templo não pertence ao nosso mundo.","kael","Então seguimos juntos. Nenhum juramento vale mais do que proteger quem ainda vive."],
	["As portas douradas","kael","As sentinelas guardam portões que antes acolhiam viajantes. Algo corrompeu seus votos.","lyra","Não confundam a sombra com aqueles que ela aprisionou."],
	["O fogo da promessa","vesta","A chama do altar não aquece mais. Ela devora a própria luz.","sol","Posso conservar sua centelha. Mas precisamos chegar ao coração do templo."],
	["A coroa do meio-dia","helios","O Arconte confunde obediência com justiça. Sua coroa é uma prisão.","astra","Não viemos tomar o trono. Viemos romper a prisão."],
	["As águas silenciosas","selene","As águas guardam memórias que nem a noite conseguiu apagar.","orion","Conheço estas ruínas. A passagem para o santuário ainda existe."],
	["A biblioteca das luas","rune","Encontrei o nome do eclipse nos registros anteriores à fundação das duas ordens.","iris","As constelações não nos dividiram. Foram nossas escolhas."],
	["O preço do silêncio","nyx","Durante anos fui enviada para caçar os que questionavam o conselho.","umbra","Agora escolha por si mesma. O medo não precisa escrever seu destino."],
	["O juramento quebrado","orion","O Guardião ergue uma muralha contra todos, até contra os seus.","lyra","Quebrar a muralha será apenas o começo. Reconstruir a confiança levará tempo."],
	["O limiar sem estrelas","umbra","O abismo não nasceu da noite. Nasceu de quem desejou possuir toda a luz.","helios","O Sol também cometeu erros. Não esconderei os nossos."],
	["Fragmentos da origem","iris","Cada fragmento aponta para a mesma constelação, antes da separação.","rune","Se a reconstruirmos, talvez o céu volte a lembrar quem fomos."],
	["A aliança impossível","astra","Solar e Lunar lutam lado a lado. É esta a resposta que negaram por séculos.","nyx","Não por um conselho, nem por uma coroa. Por escolha."],
	["A última constelação","umbra","O Senhor do Eclipse oferece poder em troca de silêncio.","astra","Recusamos. Que as estrelas voltem a pertencer a todos."]
]
# Identity, personal story, mechanical Ultimate description.
const HEROES = {
	"astra":["A lança do amanhecer","Filha de uma vigia das fronteiras solares, Astra jurou proteger as aldeias esquecidas pelo templo. Quando a primeira estrela caiu, abandonou sua patente para buscar respostas.","Dano concentrado em dobro; chance de exposição."],
	"kael":["O escudo sem trono","Kael deixou a guarda imperial quando recebeu ordens de fechar os portões aos refugiados. Seu escudo protege pessoas, não títulos.","Concede escudo a todos os aliados vivos."],
	"lyra":["A voz que cura","Lyra aprendeu a ouvir a magia nas águas do santuário. Acredita que restaurar vidas exige mais coragem do que vencer uma guerra.","Cura concentrada no aliado ferido."],
	"rune":["O cartógrafo da noite","Rune conserva mapas de constelações desaparecidas. Seu trabalho revelou que os registros das duas ordens foram alterados.","Dano em área; chance de enfraquecer inimigos."],
	"nyx":["A lâmina livre","Treinada para cumprir ordens sem perguntas, Nyx escolheu abandonar seus mestres. Agora protege aqueles que não podem escapar das sombras.","Dano concentrado, maior contra alvos abaixo de metade da vida."],
	"sol":["O fogo que acolhe","Sol levava brasas sagradas às comunidades distantes. Aprendeu que a luz é valiosa quando compartilhada, não quando guardada.","Cura em equipe e regeneração."],
	"iris":["A escriba das estrelas","Iris encontrou contradições nos livros sagrados e passou a estudar o céu diretamente. Suas descobertas aproximaram as duas ordens.","Dano em área; chance de exposição."],
	"orion":["O último juramento","Orion permaneceu no santuário após a retirada de seus companheiros. Guarda as lembranças dos que desapareceram na longa noite.","Escudo coletivo, mais forte na frente."],
	"vesta":["O coração incandescente","Vesta herdou uma forja ancestral e a transformou em refúgio. A chama de sua arma carrega os nomes de quem defendeu.","Dano concentrado; chance de queimadura."],
	"selene":["A guardiã das marés","Selene percorre as margens do santuário, recolhendo ecos de antigas batalhas. Ela procura uma forma de encerrar a guerra sem apagar a memória.","Cura coletiva e remove queimadura e enfraquecimento."],
	"helios":["A aurora sem coroa","Helios foi preparado para governar, mas renunciou ao direito de exigir lealdade. Prefere conquistar confiança protegendo a aliança.","Escudo coletivo e regeneração."],
	"umbra":["A noite que recorda","Umbra descobriu a verdadeira origem do eclipse nos arquivos proibidos. Sua magia nasceu do desejo de libertar o céu, não de dominá-lo.","Dano em área; chance de queimadura."],
	"aurel":["A lâmina do primeiro raio","Aurel patrulhava os caminhos esquecidos do templo. Após testemunhar a coragem de Astra, decidiu que sua lâmina serviria aos viajantes e não ao conselho.","Dano concentrado de 190% do poder; chance de enfraquecimento. Com Astra, começa com uma energia."],
	"seraphine":["O crescente indomável","Seraphine guardava a ponte das marés até o eclipse despedaçar seus pilares. Orion a ajudou a reunir os sobreviventes. Ela agora ergue a espada em defesa da nova aliança.","Dano de 165% do poder ao alvo e 45% aos demais inimigos. Com Orion, recebe 12 de escudo inicial."]
}

static func chapter(stage: int) -> int:
	return clampi(floori(float(stage-1)/4.0),0,2)

static func unlocked(stage: int,progress: int) -> bool:
	return stage >= 1 and stage <= 12 and stage <= progress
