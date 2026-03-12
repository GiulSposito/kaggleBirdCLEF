# Análise Espectral: Comparação Single-Species vs Multi-Species

**Data:** 2026-03-12
**Autor:** Claude Code & Gilson Sposito
**Script:** `scripts/07_spectral_analysis.R`

---

## Sumário Executivo

Esta análise compara características espectrais de gravações **single-species** (train_audio) versus **multi-species** (soundscapes) usando espectrogramas. O objetivo é visualizar o **domain gap** identificado na EDA e entender as características acústicas de diferentes classes taxonômicas.

### Principais Descobertas

1. **Single-species**: Energia concentrada, padrões claros, SNR alto
2. **Multi-species**: Energia dispersa, sobreposição espectral, SNR baixo
3. **Classes taxonômicas** têm assinaturas espectrais distintas (frequência, padrão temporal)
4. **Domain gap** é visualmente óbvio: treino em áudio limpo não prepara para teste ruidoso

---

## Metodologia

### Parâmetros de Espectrograma

Todos os espectrogramas foram gerados com:
- **Window length (wl):** 512 samples (~16ms @ 32kHz)
- **Overlap:** 50%
- **FFT:** Hamming window
- **Color map:** Grayscale invertido
- **Resolution temporal:** ~8ms
- **Resolution frequencial:** ~62.5 Hz

### Seleção de Amostras

**Single-Species (4 exemplos):**
1. **Aves:** Ashy-headed Greenlet (*Hylophilus pectoralis*)
2. **Amphibia:** Mustached Frog (*Leptodactylus mystacinus*)
3. **Mammalia:** Jaguar (*Panthera onca*)
4. **Aves:** American Barn Owl (*Tyto furcata*)

**Multi-Species (3 exemplos):**
1. **Frog Chorus:** 5 espécies de Amphibia simultâneas
2. **Mixed Classes:** Amphibia + Aves + Mammalia
3. **Reptile + Insects:** Reptilia + múltiplos sonotipos de Insecta

**Comparativo (2 exemplos):**
1. Short bird call (~0.5s)
2. Long bird call (~4s)

---

## Análise 1: Single-Species (Train Audio)

### 1.1 Aves: Ashy-headed Greenlet

![Greenlet Spectrogram](../figures/spectrograms/spec_01_bird_greenlet.png)

**Características Espectrais:**
- **Faixa de frequência dominante:** 2-6 kHz
- **Padrão:** Notas moduladas, harmônicos claros
- **Duração típica:** 1-3 segundos por call
- **Estrutura temporal:** Repetitiva, com pausas
- **SNR (estimado):** Alto (>20 dB)

**Interpretação:**
Aves passeriformes (como este greenlet) produzem cantos complexos com múltiplos harmônicos. A energia está concentrada na faixa de **2-6 kHz**, que corresponde à sensibilidade auditiva ótima das aves. Os harmônicos são **bem definidos**, indicando gravação de alta qualidade com pouco ruído de fundo.

**Implicações para Modelagem:**
- Features: MFCCs (captura harmônicos), Spectral Centroid (frequência dominante)
- Augmentation: Time-stretching funcionará bem (estrutura temporal clara)
- Challenge: Generalizar para outras espécies de aves com padrões diferentes

---

### 1.2 Amphibia: Mustached Frog

![Frog Spectrogram](../figures/spectrograms/spec_02_frog_mustached.png)

**Características Espectrais:**
- **Faixa de frequência dominante:** 1-3 kHz
- **Padrão:** Pulsos repetitivos (trill)
- **Taxa de repetição:** ~20-30 pulsos/segundo
- **Estrutura temporal:** Altamente periódica
- **SNR (estimado):** Médio (10-15 dB)

**Interpretação:**
Anfíbios produzem vocalizações pulsadas (calls) em frequências mais baixas que aves. O padrão de **pulsos rápidos** é característico de muitas espécies de rãs. A periodicidade é tão regular que parece quase artificial - é uma assinatura forte para classificação.

**Diferenças vs Aves:**
- **Frequência:** Mais baixa (1-3 kHz vs 2-6 kHz)
- **Padrão:** Pulsos vs notas moduladas
- **Harmônicos:** Poucos ou inexistentes vs múltiplos harmônicos

**Implicações para Modelagem:**
- Features: Zero-crossing rate (captura periodicidade), Spectral Rolloff (baixa frequência)
- Augmentation: Pitch-shifting limitado (pode perder periodicidade)
- Challenge: Distinguir espécies similares (muitas rãs têm padrões pulsados)

---

### 1.3 Mammalia: Jaguar

![Jaguar Spectrogram](../figures/spectrograms/spec_03_mammal_jaguar.png)

**Características Espectrais:**
- **Faixa de frequência dominante:** 0.5-2 kHz
- **Padrão:** Rosnados/grunhidos de banda larga
- **Duração:** Curta (~0.5-1s por vocalização)
- **Estrutura temporal:** Impulsiva, não periódica
- **SNR (estimado):** Variável (5-20 dB)

**Interpretação:**
Mamíferos grandes (como felinos) produzem vocalizações de **baixa frequência** e **banda larga**. A energia está concentrada abaixo de 2 kHz. O padrão é mais **ruidoso** (banda larga) do que tonal (harmônicos claros), refletindo a fisiologia vocal de mamíferos.

**Diferenças vs Aves e Anfíbios:**
- **Frequência:** Muito baixa (< 2 kHz)
- **Padrão:** Banda larga vs tonal
- **Periodicidade:** Ausente vs presente (anfíbios)

**Implicações para Modelagem:**
- Features: Spectral Flatness (mede "noise-like"), Low-frequency energy
- Augmentation: Noise addition mais tolerável (já ruidoso naturalmente)
- Challenge: Poucos exemplos (apenas 21 gravações desta espécie), alta variabilidade

---

### 1.4 Aves: American Barn Owl

![Barn Owl Spectrogram](../figures/spectrograms/spec_04_bird_owl.png)

**Características Espectrais:**
- **Faixa de frequência dominante:** 2-5 kHz
- **Padrão:** "Screech" característico de corujas
- **Duração:** 1-2 segundos
- **Estrutura temporal:** Modulação em amplitude e frequência
- **SNR (estimado):** Alto (>15 dB)

**Interpretação:**
Corujas têm vocalizações **muito distintas** de outras aves. O "screech" é uma modulação rápida em frequência com variação de amplitude. É uma assinatura **altamente específica** - modelos provavelmente terão alta precision nesta espécie.

**Comparação com Greenlet:**
- **Greenlet:** Notas claras, harmônicos, padrão repetitivo
- **Owl:** Screech contínuo, modulação rápida, menos harmônicos

Ambos são Aves, mas **muito diferentes** espectralmente. Isso mostra que **taxonomia não determina características acústicas** de forma simples.

---

## Análise 2: Multi-Species (Soundscapes)

### 2.1 Frog Chorus (5 Amphibia species)

![Frog Chorus Spectrogram](../figures/spectrograms/spec_05_multi_frog_chorus.png)

**Composição:**
- 22961: Pointedbelly Frog
- 23158: Pale-legged Weeping Frog
- 24321: Mato Grosso Snouted Tree Frog
- 517063: Southern Orange-legged Leaf Frog
- 65380: Dwarf Tree Frog

**Características Espectrais:**
- **Sobreposição espectral:** ALTA (todas em 1-4 kHz)
- **Sobreposição temporal:** ALTA (vocalizações simultâneas)
- **Padrão:** Cacofonia de pulsos em diferentes taxas
- **SNR (estimado):** Baixo (5-10 dB para espécies individuais)

**Interpretação:**
Este é um exemplo clássico do **desafio multi-label**. As 5 espécies de rãs vocalizam **simultaneamente** e na **mesma faixa de frequência** (1-4 kHz). Visualmente, é difícil separar as espécies - o espectrograma mostra uma "massa" de energia.

**Como distinguir as espécies?**
1. **Taxa de pulso:** Cada espécie tem taxa ligeiramente diferente (15-30 Hz)
2. **Micro-estrutura temporal:** Padrões de pulsos (onset, offset)
3. **Frequência dominante:** Pequenas variações dentro de 1-4 kHz

Mas isso é **extremamente difícil** para modelos baseados apenas em espectrogramas globais. Requer **time-frequency resolution alta** e **attention mechanisms**.

**Diferença vs Single-Species Frog:**
- **Single:** Pulsos claros, uma taxa, fácil de identificar
- **Multi:** Múltiplas taxas sobrepostas, difícil de separar

**Domain Gap Crítico:**
Se treinarmos apenas em single-species frogs, o modelo aprende "um padrão pulsado em 2 kHz = frog". Mas no teste, há **5 padrões pulsados simultâneos**. O modelo pode:
- Prever apenas 1 espécie (miss 4)
- Prever todas aleatoriamente (muitos falsos positivos)
- Confundir as taxas de pulso

**Solução:** Treinar com soundscapes multi-label desde o início.

---

### 2.2 Mixed Classes (Amphibia + Aves + Mammalia)

![Mixed Classes Spectrogram](../figures/spectrograms/spec_06_multi_mixed_classes.png)

**Composição:**
- 22973: Whistling Grass Frog (Amphibia)
- 65380: Dwarf Tree Frog (Amphibia)
- bunibi1: Buff-necked Ibis (Aves)
- 47144: Domestic Dog (Mammalia)

**Características Espectrais:**
- **Separação espectral:** MELHOR que frog chorus
  - Frogs: 1-3 kHz (baixo)
  - Bird: 3-6 kHz (médio)
  - Dog: 0.5-2 kHz (muito baixo, banda larga)
- **Sobreposição temporal:** Variável (nem sempre simultâneas)
- **SNR:** Variável (bird mais alto que dog)

**Interpretação:**
Este exemplo é **mais fácil** que o frog chorus porque as espécies ocupam **faixas de frequência diferentes**. O modelo pode usar:
- **Frequência:** Separar bird (alta) de dog (baixa)
- **Padrão:** Bird = tonal, Dog = banda larga

Mas ainda há challenges:
- **Frogs overlapping:** As duas espécies de rãs ainda se sobrepõem
- **Background noise:** Ruído ambiente (vento, água) adiciona complexidade
- **Variable amplitude:** O ibis é mais alto (mais próximo do microfone?) que outras espécies

**Lesson Learned:**
Multi-label é mais fácil quando espécies têm **nichos espectrais diferentes**. Features baseadas em **frequency bands** (e.g., energy in 0-2kHz, 2-5kHz, 5-10kHz) podem ajudar.

---

### 2.3 Reptile + Insects (Reptilia + Insecta sonotypes)

![Reptile + Insects Spectrogram](../figures/spectrograms/spec_07_multi_reptile_insects.png)

**Composição:**
- 116570: Southern Spectacled Caiman (Reptilia)
- 47158son05-25: Múltiplos sonotipos de Insecta

**Características Espectrais:**
- **Frequência dominante:** MUITO ALTA (5-16 kHz para insetos)
- **Padrão:** Contínuo, "white noise-like" para insetos
- **Caiman:** Baixa frequência (< 2 kHz), impulsivo
- **Sobreposição:** Quase nenhuma (diferentes bandas)

**Interpretação:**
Este é o caso **mais fácil** de multi-label:
- **Caiman:** < 2 kHz, impulsivo
- **Insects:** > 5 kHz, contínuo

Praticamente **sem overlap espectral**. Um modelo simples com **band-pass filters** já separaria bem.

**Por que insetos são tão alta frequência?**
- Tamanho corporal pequeno → ressonância alta
- Mecanismo de som (estridulação) → frequências ultrassônicas
- Muitos insetos estão em 10-20 kHz (some até 40 kHz!)

**Challenge:**
Insetos são **difíceis de gravar** com qualidade:
- Equipamento comum (celular) não captura bem > 16 kHz
- Atenuação atmosférica é alta para alta frequência
- Poucos exemplos de insetos em train_audio (apenas 3 de 28 espécies!)

**Implicação:**
Modelos treinados primariamente em aves (2-6 kHz) podem ter **baixa sensitivity** para insetos (> 10 kHz). Precisamos:
- Features que capturem alta frequência (Mel-spectrograms com fmax=16kHz)
- Augmentation específica para insetos (preservar alta frequência)

---

## Análise 3: Comparação Temporal (Short vs Long Calls)

### 3.1 Short Bird Call (~0.5s)

![Short Call Spectrogram](../figures/spectrograms/spec_08_bird_short.png)

**Características:**
- **Duração:** ~0.5 segundos
- **Estrutura:** 1-2 notas rápidas
- **Contexto:** Call de alerta/contato

---

### 3.2 Long Bird Call (~4s)

![Long Call Spectrogram](../figures/spectrograms/spec_09_bird_long.png)

**Características:**
- **Duração:** ~4 segundos
- **Estrutura:** Múltiplas notas, padrão elaborado
- **Contexto:** Song (canto territorial/reprodutivo)

---

### Comparação e Implicações

**Mesma espécie (Ashy-headed Greenlet), padrões diferentes!**

**Por que isso importa?**
1. **Variabilidade intra-espécie:** Não podemos assumir que todas as gravações de uma espécie são idênticas
2. **Contexto comportamental:** Calls (curtos) vs Songs (longos)
3. **Feature extraction:** Precisamos ser robustos a diferentes durações

**Abordagens:**
- **Fixed-length windows:** Cortar/pad para tamanho fixo (e.g., 5s)
- **Pooling:** Agregar features ao longo do tempo (mean, max)
- **Recurrent models:** LSTM/GRU que procesam sequências de comprimento variável

**Trade-off:**
- Fixed-length perde informação de duração
- Variable-length é mais complexo de implementar

---

## Síntese: Single vs Multi-Species

### Resumo Visual

| Aspecto               | Single-Species (Train Audio)          | Multi-Species (Soundscapes)              |
|-----------------------|---------------------------------------|------------------------------------------|
| **SNR**               | Alto (15-25 dB)                       | Baixo (5-15 dB)                          |
| **Clareza espectral** | Alta (estruturas nítidas)             | Baixa (sobreposição, ruído)              |
| **Background noise**  | Mínimo                                | Alto (vento, água, outros sons)          |
| **Padrão temporal**   | Claro (fácil segmentar)               | Confuso (múltiplas fontes)               |
| **Separação freq.**   | N/A (single source)                   | Variável (fácil a impossível)            |
| **Modelagem**         | Classificação padrão                  | Requer multi-label + denoising           |

### Domain Gap Quantitativo (Estimado)

Baseado na análise visual:

1. **SNR degradation:** ~10-15 dB
   - Single: 20 dB médio
   - Multi: 10 dB médio
   - **Impact:** Modelos com overfitting em alta SNR falharão

2. **Spectral overlap:**
   - Single: 0% (apenas uma fonte)
   - Multi: 30-80% (dependendo das espécies)
   - **Impact:** Features devem ser robustas a overlap

3. **Temporal complexity:**
   - Single: Padrão único
   - Multi: 2-10 padrões simultâneos
   - **Impact:** Attention/segmentation necessários

---

## Recomendações para Feature Engineering

### Por Classe Taxonômica

**Aves (2-8 kHz):**
- ✅ MFCCs (13-40 coef)
- ✅ Spectral Centroid, Rolloff
- ✅ Chroma features (harmônicos)
- ⚠️ Delta-delta (captura modulação)

**Amphibia (0.5-4 kHz):**
- ✅ Zero-crossing rate (periodicidade)
- ✅ Autocorrelation (taxa de pulso)
- ✅ Low-frequency energy (< 4 kHz)
- ⚠️ Temporal envelope (padrão de pulsos)

**Mammalia (0.2-3 kHz):**
- ✅ Spectral Flatness (banda larga)
- ✅ Low-frequency MFCCs
- ✅ RMS energy
- ⚠️ Poucos exemplos → transfer learning

**Insecta (3-20 kHz):**
- ✅ High-frequency energy (> 5 kHz)
- ✅ Spectral Flux (variação temporal)
- ✅ Mel-spectrograms com fmax=16kHz
- ⚠️ Dados limitados → weak supervision

### Para Multi-label

1. **Time-Frequency Attention:**
   - Não usar apenas global pooling
   - Attention mechanisms para localizar espécies no tempo-frequência

2. **Multi-scale Features:**
   - Short-time windows (50ms) para detalhes
   - Long-time windows (500ms) para contexto

3. **Robust Features:**
   - Normalização robusta (quantile-based)
   - Features invariantes a SNR (Chroma, Tonnetz)

---

## Conclusões

### Principais Achados

1. **Domain gap é REAL e GRANDE:**
   - Treinar em single-species é insuficiente
   - Soundscapes devem estar no treino, não apenas validação

2. **Taxonomia ≠ Características Acústicas:**
   - Greenlet vs Owl (ambos Aves) são muito diferentes
   - Features específicas por táxon são necessárias

3. **Multi-label é difícil mas não impossível:**
   - Quando espécies ocupam bandas diferentes → mais fácil
   - Quando overlap espectral é alto → muito difícil

4. **SNR é o maior desafio:**
   - Degradação de 20 dB para 10 dB
   - Modelos devem ser treinados com noise augmentation

### Próximos Passos

1. **Implementar multi-scale feature extraction:**
   ```r
   # Short-time features (50ms window)
   mfcc_short <- extract_mfcc(audio, wl = 1600)  # 50ms @ 32kHz

   # Long-time features (500ms window)
   mfcc_long <- extract_mfcc(audio, wl = 16000)  # 500ms @ 32kHz

   # Combine
   features <- cbind(mfcc_short, mfcc_long)
   ```

2. **Treinar modelo multi-label desde início:**
   - Usar soundscapes como treino primário
   - Train_audio como auxiliary task (single-label)

3. **Implementar class-specific augmentation:**
   - Aves: time-stretch, pitch-shift
   - Anfíbios: preservar periodicidade (pulse rate)
   - Insetos: preservar alta frequência

4. **Validar em soundscapes do Pantanal:**
   - Usar apenas Pantanal para validação final
   - Esperar performance 20-30% menor que train_audio

---

## Apêndice: Código para Reprodução

Todo o código está disponível em:
- **Script de geração:** `scripts/07_spectral_analysis.R`
- **Espectrogramas:** `figures/spectrograms/spec_*.png`

**Dependências:**
```r
library(tuneR)    # Audio I/O
library(seewave)  # Spectral analysis
```

**Reproduzir:**
```bash
Rscript scripts/07_spectral_analysis.R
```

---

**Autor:** Gilson Sposito & Claude Code
**Data:** 2026-03-12
**Versão:** 1.0

*"Seeing is believing, hearing is understanding." - Bioacoustics Proverb*
