# Janela do Céu

Um dia vi um 747 passando pela minha janela e quis ser avisado na próxima vez. Foi daí que saiu este app de Mac: ele acompanha os aviões da região e manda uma notificação pouco antes de um Boeing 747 ou um Airbus A380 aparecer na sua vista.

Você marca no mapa onde fica a janela e para onde ela olha. O app lê a posição dos aviões a cada 10 a 30 segundos, prevê o caminho de cada um e calcula se ele vai cruzar o pedaço de céu que você enxerga. O aviso diz de que lado o avião aparece, a que altura acima do horizonte e por quanto tempo fica visível.

Precisa de macOS 26 ou mais novo e das ferramentas de linha de comando da Apple. Não precisa de Xcode, conta nem chave de API.

## Instalar

1. Baixe o código em Code > Download ZIP e descompacte.
2. Se ainda não tiver as ferramentas da Apple, rode `xcode-select --install` no Terminal.
3. No Terminal, digite `zsh ` (com espaço), arraste o arquivo `montar.sh` para a janela e aperte Enter. Em alguns segundos aparece "Janela do Céu.app" nesta pasta.
4. Abra o app e permita as notificações.

## Configurar

1. Busque seu endereço e clique no mapa onde fica a janela. Depois clique em algo que você vê bem no meio dela.
2. Ajuste "Céu começa em" até a altura em que acabam os prédios. Um punho com o braço esticado mede uns 10°.
3. Em "Altitude da janela", use a altitude do nível do mar: em São Paulo, uns 760 m mais 3 m por andar.
4. Prefira "Avisar 1 min antes". Em São Paulo, uns 7% desses avisos são falsos; com 3 minutos, 27%.
5. Clique em "Salvar".
6. Para conferir, ligue "Todos os aviões, para testar" por alguns minutos.

Para o app abrir sozinho, clique no aviãozinho da barra de menu e marque "Abrir ao ligar o Mac".

## Se o aviso não aparecer

Clique em "Testar aviso". Se nada surgir na tela, o modo Foco ou o Não Perturbe do Mac está segurando. Adicione o app aos permitidos em Ajustes do Sistema > Foco.

O app só vigia com o Mac acordado e com internet.

## Dados

As posições dos aviões vêm do adsb.fi, com o adsb.lol de reserva. Os dois recebem um ponto arredondado para meio grau, nunca a posição da janela, que fica só no seu Mac. O mapa e a busca de endereço são da Apple.

Para prever o caminho, o app compara cada avião com os que passaram em volta de São Paulo de 19 a 21 de dezembro de 2026. Essas rotas ficam em `Dados/rotas.bin`, só com posição e altitude, e vêm do [histórico do adsb.lol](https://github.com/adsblol/globe_history_2026), de licença ODbL. Longe de São Paulo, a previsão é em linha reta.

Para refazer as rotas, rode `Ferramentas/baixa-historico.py` para cada dia (uns 3,5 GB de download) e depois `Ferramentas/gera-rotas.py`.

## Contribuir

Mande um pull request. O `montar.sh` compila, roda os testes e monta o app. Para mudar a previsão, compare antes e depois com `Ferramentas/aferir.swift`.

## Licença

O código é aberto, sob a [licença MIT](LICENSE). O arquivo `Dados/rotas.bin` segue a [ODbL](Dados/LICENCA.md), a licença do adsb.lol. O adsb.fi só permite uso pessoal e não comercial dos dados dele e pede crédito com link.
