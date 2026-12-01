# Astral: Crônicas | Direção de arte v1.0
Status: direção estética aprovada pelo proprietário em 29/11/2026. Nome do jogo permanece provisório. Valores de paleta e especificações de produção abaixo são decisões de implementação propostas, passíveis de refinamento após a primeira amostra.

## Princípio obrigatório
Gacha RPG auto-battler de fantasia celestial com arte ANIME 2D bonita, épica e colecionável. Retratos e splash arts com acabamento profissional de ilustração anime, linhas controladas, anatomia estilizada, cel shading com luz dramática e detalhes seletivos. Não usar chibi, pixel art, render 3D, fotorrealismo ou ícones genéricos como visual definitivo dos heróis. Personagens da batalha são versões 2D simplificadas, não chibi, da mesma identidade. Proporções heroicas, faces expressivas, silhuetas fortes, roupas e armas reconhecíveis. Referências comerciais são inspiração de qualidade, não autorização para copiar personagens, logos, interfaces ou assets.

## Linguagem visual
- Atmosfera: épica, elegante, arcana, refinada; fantasia cósmica com ruínas, constelações, relíquias e arquitetura ritualística.
- UI: clean premium, hierarquia clara, superfícies escuras, ornamentos finos apenas nas bordas e pontos de destaque. Sem excesso de brilho, texto ou detalhes na arena.
- Base: fundo #0B1020, superfície #172139, borda #43536C, texto #F4F1E9, texto secundário #A7B5CD.
- Solar: #F4C66B ouro, #FFF1CE luz, #D87834 âmbar. Motivos de raios, círculos solares, lanças, halos; sagrada e nobre.
- Lunar: #B39AF3 violeta, #C8D8F2 prata fria, #4D5CA9 azul. Motivos de crescentes, órbitas, névoa e sigilos; mística e elegante.
- Raridades: R #809CBF, SR #B58CEB, SSR #F2CB71. Usar rótulo R/SR/SSR e forma da moldura, nunca só cor.
- HP #52D4A5, energia #74B7FF, queimadura #F18A55, exposição #F1CD79, enfraquecimento #B18CDE, regeneração #63D6C3, escudo #A6C8F5. Status devem ter ícone e nome no detalhe.

## Heróis: brief inicial (não constitui arte final)
| Herói | Silhueta e motivo |
|---|---|
| Astra | lanceira solar, armadura leve marfim/dourado, lança radiante |
| Kael | guardião solar, armadura robusta, escudo circular e brasão solar |
| Lyra | curandeira lunar, vestes prata/lilás, cetro com crescente |
| Rune | mago lunar, manto e grimório orbital |
| Nyx | assassina lunar, lâminas curvas e silhueta ágil |
| Sol | suporte solar, vestes cerimoniais e orbe luminoso |
| Iris | maga solar, prismas e tecidos luminosos |
| Orion | guardião lunar, armadura pesada azul-prata, escudo crescente |
| Vesta | guerreira solar, lâmina flamejante e detalhes âmbar |
| Selene | suporte lunar, manto fluido e motivos de maré |
| Helios | guardião SSR solar, armadura real com halo monumental |
| Umbra | mago SSR lunar, coroa de eclipse e manto cósmico |
Designs, roupas e aparências originais; beleza e imponência sem depender de sexualização. Raridade não reduz qualidade estética de personagens R.

## Assets e produção
Cada herói deve possuir uma ficha de referência de identidade, splash art vertical (alvo 1024x1536), retrato recortável, sprite de batalha de corpo inteiro com transparência (alvo 512x768; reduzir em runtime se necessário), e variações de pose/efeito coerentes. Fixar a aparência antes de criar poses. Preferir camadas 2D ou animação por tween/rig para idle, ataque, impacto, derrota e Ultimate; efeitos independentes para economizar produção. Não confundir um retrato com um sprite jogável.
- Cenários: 16:9 (alvo 1920x1080), perspectiva consistente, chão e espaço livres para 4v4. Três ambientes iniciais: templo solar, jardim lunar e santuário do eclipse. Fundo sem personagens, texto ou UI embutida.
- UI: layout paisagem 960x540 lógico; testar escalas mobile e áreas de toque. Texto editável no Godot, não incorporado em imagens. Ícones e molduras modulares, transparência real. Fontes com licença de distribuição e cobertura PT-BR; títulos serifados e interface sans legível.
- Organizar originais e exportados por ID; controlar dimensões, transparência, licenças e tamanho. Web/Android precisam passar pelo CI após integração. Assets finais não devem conter marcas de terceiros.
- Gacha: portal astral, sequência de revelação pulável, R/SR/SSR legíveis, splash art em destaque; sem compras reais nesta fase.
- Batalha: dois grupos 4v4 com corpos inteiros, frente e retaguarda legíveis, HP e energia, dano flutuante, efeitos e Ultimate de curta duração. Preservar automatismo e controles de pausa/velocidade; oferecer redução de flashes e tremor. Nenhum efeito altera regra do motor.
- Menu, campanha, coleção, formação e resultado: repetir identidade e tokens, privilegiar legibilidade, sem poluição visual.

## Ponte sonora
Menu: etéreo e elegante; combate: orquestral/fantasia épica com pulsação; chefe: tensão solene; invocação: arcos sonoros e sinos; SSR: revelação celestial. Solar quente e metálica; Lunar fria e reverberante. Sons originais ou licenciados; música em loop, SFX separados, volumes e mute independentes. Evitar sons agressivos/repetitivos e assegurar que silenciar não afete a jogabilidade.

## Critérios de aceite
1. Primeira amostra: Astra, Nyx e Helios como representantes R, SR e SSR e contraste de facções. Validar mesma linguagem antes dos demais.
2. Splash art, retrato e sprite identificáveis como o mesmo herói; armas, cabelo, paleta e figurino consistentes.
3. Batalha legível em celular, sem tapar vida/energia/status; nenhum personagem chibi.
4. Gacha apresenta arte original e recompensa clara, sem comprometer acessibilidade.
5. CI Web e Android verdes; aprovação visual e sonora em playtest real antes de declarar acabamento final.

## Celestial UI foundation (v0.0.41)
Original scalable SVG nine-slice frames, 18 semantic celestial emblems, orbital decoration and shared scene composition. The approved existing hero art and scenery are reused. The sanctuary has a central rotating featured hero, contextual destinations and an adventure card; the online and offline presenters expose separate read-only state. Existing campaign, collection, formation, summon and battle flows remain the source of gameplay behavior. No fake balances, notifications, purchases or automatic resource grants. Reduced motion/economy mode disables ambient lobby animation. All new labels remain live Godot text. Screenshots are review evidence, not automatic artistic approval. Dedicated new painted lobby backdrop, bespoke font licensing, full safe-area pass, complete downstream screen redesign and physical device qualification remain open.
