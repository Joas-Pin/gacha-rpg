# Astral 0.0.25 | Guia de playtest beta

## Instalação segura
- Web: abra a prévia GitHub Pages após a aprovação e implantação da versão. O armazenamento é local à origem e ao navegador; modo privado ou limpeza de dados pode apagar progresso.
- Android: obtenha o APK arm64-v8a do workflow Android debug APK do commit aprovado e confira versão 0.0.25 e o SHA-256 no manifesto. O APK debug é apenas para testes.
- Antes de atualizar, em Ajustes > Backup portátil, gere e guarde o código fora do jogo. Se a assinatura não coincidir, não desinstale sem verificar o backup. Não compartilhe o código em relatórios públicos.
- O APK beta com chave persistente requer configuração prévia de secrets e execução manual na main; ainda é um build debug re-assinado, não um AAB de loja.

## Procedimento em aparelho físico
Repita em um aparelho de entrada e outro recente, em paisagem, usando o mesmo estágio e composição. Registre modelo, Android/navegador, resolução, versão, qualidade, temperatura aproximada e duração da sessão.

1. Faça três inicializações a frio; cronometre até o menu interativo. Compare com o tempo parcial mostrado em Ajustes > Desempenho.
2. Teste navegação, toque, recortes/notches, invocação, coleção, formação e retorno à campanha.
3. Jogue 10 minutos em Normal e 10 em Econômico; teste 1x/2x/4x, pausa, ultimate, chefes, som e movimento reduzido. Registre travamentos e aquecimento. Para FPS e memória total durante combate use ferramentas de perfil do aparelho; o painel interno mede a tela de diagnóstico e alocação estática do motor.
4. Salve, feche e reabra. Confirme ouro, cristais, heróis, equipe, equipamento, progresso e configurações. Teste exportar e restaurar backup usando um perfil de teste. Confirme que código inválido não altera o perfil.
5. Teste suspensão, retorno, perda de foco e interrupção de áudio. Confirme ausência de recompensa duplicada.
6. Registre resultado de cada etapa como passou/falhou/não executado. Não trate CI como benchmark físico.

## Relatório de falha
Versão/commit; plataforma e modelo; perfil gráfico; passos para reproduzir; resultado esperado e observado; frequência; captura ou log sem dados pessoais. Copie o diagnóstico local se útil. Não envie códigos de backup ou chaves de assinatura.

## Critérios de distribuição
CI verde, revisão visual, integridade dos artefatos, atualização de save validada, nenhum bloqueador de progresso, assinatura persistente configurada para atualizações Android. Defina metas de desempenho a partir de medidas reais. Não há aprovação de loja ou de distribuição pública nesta sprint.
