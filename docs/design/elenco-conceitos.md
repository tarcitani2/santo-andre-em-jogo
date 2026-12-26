# Elenco andreense — reconceitos e novos personagens

Estudos de personagens de **Santo André em Jogo**, com marcas fictícias e referências aos bairros da cidade.

## Status das pranchas (25/12/2026)

Os nove personagens têm pranchas em `docs/design/pranchas-novas/`. As revisões de Valdir, Tonho, Doidinho e Dona Lurdes levam o sufixo `_v2`. As artes são estudos para o elenco e ainda não foram integradas à partida.

## Checklist padrão de cada personagem para entrar no jogo

- Prancha completa em JPG ou PNG em `docs/design/pranchas-novas/` (5 vistas, 6 expressões, detalhes, paleta e ações)
- Palco de seleção: `client/art/stage/<slug>/back.webp` e `hero.webp` (`1600×1512` RGBA)
- Corpo de vitória/jogada: `body.png` / `joy`
- Rixas de ida e volta com cada um do elenco em `client/scripts/actor/feuds.gd`, **obrigatório**: ver “Rixas” em [direção visual](direcao-visual.md)
- 10 expressões em `client/art/fichas/<slug>/` e `client/art/fichas_hd/<slug>/`: `calm`, `wary`, `rage`, `shock`, `smug`, `loss`, `bored`, `laugh`, `sweat`, `cheer` (todas com `mipmaps/generate=true`)

---

## Reconceitos (substituem personagens atuais)

### 1. `operario` → **Seu Valdir da Vólquis**
![Prancha de Seu Valdir da Vólquis](pranchas-novas/valdir_volquis_v2.png)

[Versão anterior com o emblema VA](pranchas-novas/valdir_volquis.jpg)

- **Raiz e paródia** — Metalúrgico aposentado da linha de montagem do ABC. A Vólquis usa um monograma invertido em creme sobre um círculo azul-marinho.
- **Visual e silhueta** — Cerca de 58 anos, bigode grosso, têmporas grisalhas e barriguinha de churrasco. Camisa azul de montadora com mangas dobradas e emblema sobre o crachá, paninho vermelho de graxa no cinto, copo americano, chaveiro de carro clássico, calça de brim e botina surrada.
- **Paleta:** Azul-montadora `#5266B8`, vermelho-pano `#B3202F`, mostarda-crachá `#F0A81C`.
- **Temperamento:** Explosivo (`HOT`).
- **Frase:** *"35 anos de firma! Isso aqui era tudo mato!"*
- **Qualidades:** `Linha de Montagem` · `Hora Extra` · `Churrasco`
- **Cenário do palco:** Portão de montadora no ABC com chaminés, carrinhos estilizados e placa da Via Anchieta / Av. Industrial.

### 2. `doidinho` → **Doidinho do Centro** *(Redesign)*
![Doidinho do Centro e a gangue caramelo](pranchas-novas/doidinho_redesign_v2.jpg)

[Versão anterior com jaqueta](pranchas-novas/doidinho_redesign.jpg)

- **Raiz:** Figura folclórica do Calçadão da Oliveira Lima.
- **Visual e silhueta** — Muito magro, bronzeado e sem camisa, com a alça da bolsa cruzando o peito, bermuda larga remendada e chinelos gastos. Cabelo branco espetado, bigodão enrolado, cavanhaque e dente de ouro. Carrega o jornal e o chaveiro gigante na companhia dos dois caramelos.
- **Paleta** — Bronzeado `#D88C4A`, caramelo `#D9822B`, azul desbotado `#3E586B`, vermelho `#9E2A2B` e creme `#F6E5C7`.
- **Temperamento:** Avoado (`DREAMY`).
- **Frase:** *"Eu conheço o dono!"*
- **Qualidades:** `Contatos` · `Matilha` · `Improviso`
- **Cenário do palco:** Calçadão da Oliveira Lima com arcos metálicos e a gangue de cachorros caramelo ao redor.

---

## Novos personagens andreenses

### 3. **Cadu do BCT** (`cadu_bct`)
![Prancha Cadu do BCT](pranchas-novas/cadu_bct.jpg)
- **Raiz / paródia:** Estudante eterno e militante de assembleia da **"UF-ABÊCÊ"** (*Bacharelado em Ciência e Tecnologia*, piadas recorrentes de duplo sentido com `"BCT"`).
- **Visual e silhueta:** Cabelo bagunçado/coque samurai, óculos redondos finos, moletom verde-floresta surrado com `"BCT"` em destaque e brasão átomo+engrenagem, ecobag estufada de xerox, caneca de alumínio no mosquetão, cordão do RU, pulseiras de miçanga, megafone e chinelo com meia.
- **Paleta:** Verde-federal `#2E7D32`, bege-ecobag `#E8D8B8`, preto `#131014`.
- **Temperamento:** Dramático (`DRAMATIC`).
- **Frase:** *"Tô sofrendo no BCT, mas já já me formo!"*
- **Qualidades:** `Assembleia` · `Bandejão` · `BCT`
- **Cenário do palco:** Prédios espelhados inclinados do campus na Av. dos Estados.

### 4. **Seu Tonho da C.P.T.R.E.M.** (`tonho_cptrem`)
![Prancha de Seu Tonho da C.P.T.R.E.M.](pranchas-novas/tonho_cptrem_v2.jpg)

[Versão anterior com o colete refletivo](pranchas-novas/tonho_cptrem.jpg)

- **Raiz e paródia** — Maquinista veterano da Linha 10-Turquesa da C.P.T.R.E.M., Companhia Paulista de Trens em Espera Máxima.
- **Visual e silhueta** — Camisa cinza com dois bolsos, gola, vista e barras das mangas em azul-marinho. Crachá no cordão vermelho, calça e sapatos escuros, quepe torto com o brasão fictício CPTRM, bigodão quadrado, apito prateado e rádio com antena torta. Na última ação, aponta a placa *“VELOCIDADE REDUZIDA”*.
- **Paleta** — Cinza, vermelho, azul-marinho, preto e creme. O turquesa aparece no trem.
- **Temperamento:** Explosivo (`HOT`).
- **Frase:** *"Atenção: operação com maiores intervalos!"*
- **Qualidades:** `Linha 10` · `Sem Ar` · `Atraso`
- **Cenário do palco:** Plataforma da Estação Santo André com passarela de ferro e trem turquesa chegando.

### 5. **Dona Lurdes da Neblina** (`lurdes_neblina`)
![Dona Lurdes de colete, jeans e tênis na neblina da estação](pranchas-novas/lurdes_neblina_v2.jpg)

[Versão anterior com chapéu e capa](pranchas-novas/lurdes_neblina.jpg)

- **Raiz** — Em Paranapiacaba, chamam Dona Lurdes de Bruxa do Cambuci. A fruta aparece só na fala e no apelido.
- **Visual e silhueta** — Senhora de 70 anos com coque branco solto, óculos redondos na ponta do nariz e sorriso maroto. Usa colete acolchoado verde sobre malha ameixa, jeans de barra dobrada, tênis e bolsa transversal mostarda. O broche lembra o relógio da estação. Carrega uma caneca esmaltada e um guarda-chuva para a garoa.
- **Paleta** — Verde-cambuci `#4E6E3A`, roxo-névoa `#5E3A6B`, cinza-neblina `#B8BFC2`, mostarda `#F4B025` e creme `#F6E5C7`.
- **Temperamento:** Debochada (`CYNIC`).
- **Frase:** *"Um golinho de cambuci e essa rua é minha!"*
- **Qualidades:** `Cambuci` · `Mandiga` · `Neblina`
- **Cenário do palco:** Relógio da estação e casinhas de madeira inglesas envoltas em névoa.

### 6. **Cleiton do Panfleto** (`cleiton_panfleto`)
![Prancha de Cleiton do Panfleto](pranchas-novas/cleiton_panfleto.jpg)
- **Raiz:** Puxador/promotor de rua incansável do **Calçadão da Rua Coronel Oliveira Lima**.
- **Visual e silhueta:** Camisa polo/colete laranja e amarelo chamativo com crachá *"ENTRADA GRÁTIS"*, viseira torta, pochete estufada de panfletos, tênis de corrida gasto, leque absurdo de cartãozinhos coloridos numa mão e a outra apontando para a galeria.
- **Paleta** — Laranja `#EF6C00`, amarelo `#F4B025`, vermelho `#CC262E`, preto `#131014` e creme `#F6E5C7`.
- **Temperamento:** Explosivo (`HOT`).
- **Frase:** *"Entra sem compromisso, patrão!"*
- **Qualidades:** `Cartãozinho` · `Calçadão` · `Insistência`
- **Cenário do palco:** Calçadão da Oliveira Lima cheio de letreiros de óticas, galerias e panfletos voando.

### 7. **Rô do Beco Diana** (`ro_beco_diana`)
![Prancha de Rô do Beco Diana](pranchas-novas/ro_beco_diana.jpg)
- **Raiz:** Figura glamorosa, debochada e temida da vida noturna da **Travessa Diana** no Centro (tom de gibi pop-art/botequim, PG-13).
- **Visual e silhueta:** Cabelo volumoso com mechas, batom vermelho forte, brincões dourados, estola magenta/vinho sobre jaqueta de vinil/oncinha, bolsa pequena brilhante, salto plataforma e olhar de quem sabe todos os segredos da cidade.
- **Paleta** — Magenta `#C2185B`, vinho `#6B122B`, dourado `#F4B025`, preto `#131014` e creme `#F6E5C7`.
- **Temperamento:** Debochada (`CYNIC`).
- **Frase:** *"Teu segredo custa só essa rua!"*
- **Qualidades:** `Madrugada` · `Segredos` · `Olho Clínico`
- **Cenário do palco:** Esquina noturna do Centro com placa azul *"Travessa Diana — Centro"* sob luz quente de poste.

### 8. **Gilvão da Obra** (`gilvao_obra`)
![Prancha de Gilvão da Obra](pranchas-novas/gilvao_obra.jpg)
- **Raiz / paródia:** Sátira cívica escrachada de prefeito hiperconectado de Santo André (paródia de inaugurações e Reels constantes).
- **Visual e silhueta:** Cabelo perfeitamente alinhado, sorrisão de outdoor político, camisa social branca sob colete azul e amarelo *"PREFEITURÃO"*, tesoura dourada gigante de cortar fita, celular gravando vertical na outra mão e capacete branco de obra debaixo do braço.
- **Paleta** — Azul `#1976D2`, amarelo `#F4B025`, vermelho `#CC262E`, branco `#FFF6E4` e preto `#131014`.
- **Temperamento:** Dramático (`DRAMATIC`).
- **Frase:** *"Mais uma obra entregue! Grava pro Reels!"*
- **Qualidades:** `Inauguração` · `Asfalto Novo` · `Reels`
- **Cenário do palco:** Prédio e espelho d'água do Paço Municipal com fita vermelha, cones e refletores.

### 9. **Biel do Liceuzão** (`biel_liceuzao`)
![Prancha de Biel do Liceuzão](pranchas-novas/biel_liceuzao.jpg)
- **Raiz / paródia:** Adolescente riquinho e mimado do colégio de elite *"Liceuzão"* (paródia do Colégio Liceu Jardim, Bairro Jardim).
- **Visual e silhueta:** Adolescente esguio, cabelo cortininha impecável, suéter/colete escolar azul-marinho e creme com brasão fictício *"LJ"* sobre polo branca, fone sem fio, tênis importado gigante, copão gelado gourmet, celular de última geração e cartão preto saindo do bolso.
- **Paleta** — Azul-colegial `#283593`, creme `#FFF6E4`, dourado `#F4B025`, vinho `#8B1B2D` e preto `#131014`.
- **Temperamento:** Debochado (`CYNIC`).
- **Frase:** *"Fala com o meu pai, nem sei quanto custa!"*
- **Qualidades:** `Mensalidade` · `Cartão Black` · `SUV na Porta`
- **Cenário do palco:** Portão pomposo do colégio no Bairro Jardim com fila dupla de SUVs.
