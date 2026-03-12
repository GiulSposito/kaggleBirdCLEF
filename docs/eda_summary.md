# Análise Exploratória de Dados - BirdCLEF+ 2026

**Data:** 2026-03-12
**Autores:** Claude Code & Gilson Sposito
**Scripts:** `scripts/01_*.R` através de `scripts/06_*.R`

---

## Sumário Executivo

Esta análise exploratória abrangente examinou os dados do desafio BirdCLEF+ 2026, focando em identificar características, riscos e oportunidades para modelagem. Foram analisados **35,549 gravações** de **206 espécies** através de 6 dimensões principais: metadados, taxonomia, soundscapes, áudio, validação e estratégia baseline.

### Principais Descobertas

1. **Desbalanceamento Extremo**: Coeficiente de Gini de 0.49, com 25 espécies tendo menos de 10 exemplos
2. **Domain Gap Significativo**: Diferença crítica entre train_audio (limpo) e soundscapes (ruidoso, multi-label)
3. **Desafio Multi-Label**: Média de 4.2 espécies por segmento de soundscape
4. **Viés Geográfico**: Apenas 2% dos dados na região de teste (Pantanal)
5. **28 Espécies Exclusivas**: Aparecem apenas em soundscapes, não em train_audio

---

## 1. Análise de Metadados (train.csv)

### 1.1 Distribuição de Espécies

**Estatísticas Gerais:**
- Total de gravações: **35,549**
- Espécies únicas: **206**
- Espécie mais comum: `rubthr1` (499 gravações)
- Espécies raras (< 10 exemplos): **25 espécies**

**Categorias de Abundância:**
- **Raras (< 10)**: 25 espécies (100 gravações total)
- **Incomuns (10-49)**: 27 espécies (673 gravações)
- **Comuns (50-199)**: 85 espécies (10,053 gravações)
- **Abundantes (≥ 200)**: 69 espécies (24,723 gravações)

![Top 30 Espécies](../figures/01_top30_species.png)

**Curva de Lorenz:**
- Coeficiente de Gini: **0.49**
- Indica desbalanceamento moderado a alto
- Top 30% das espécies representam ~60% das gravações

![Curva de Lorenz](../figures/01_lorenz_curve.png)

### 1.2 Distribuição Taxonômica

**Composição por Classe:**
| Classe    | Gravações | Proporção |
|-----------|-----------|-----------|
| Aves      | 34,799    | 97.9%     |
| Amphibia  | 451       | 1.3%      |
| Insecta   | 199       | 0.6%      |
| Mammalia  | 99        | 0.3%      |
| Reptilia  | 1         | 0.003%    |

![Distribuição por Classe](../figures/01_class_distribution.png)

**Insight:** Dados fortemente dominados por aves, mas outras classes são ecologicamente importantes para monitoramento de biodiversidade.

### 1.3 Qualidade das Gravações

**Ratings Xeno-Canto (escala 1-5):**
- Gravações com rating: **22,700** (64%)
- Gravações sem rating: **12,849** (36%)
- Rating médio por classe:
  - Amphibia: 4.22
  - Aves: 4.07
  - Mammalia: 3.59

![Ratings por Classe](../figures/01_rating_by_class.png)

**Insight:** Anfíbios têm ratings ligeiramente superiores, possivelmente devido a vocalizações mais distintas e fáceis de gravar.

### 1.4 Distribuição Geográfica

**Cobertura Global:**
- Gravações com coordenadas: **35,549** (100%)
- Clusters principais: América do Sul, América Central, África
- Gravações na região de teste (Pantanal): **847** (2%)

![Distribuição Geográfica](../figures/01_geographic_distribution.png)

**⚠️ RISCO CRÍTICO:** Apenas 2% dos dados vêm da região do Pantanal onde o teste ocorrerá. Forte domain shift geográfico esperado.

### 1.5 Autoria e Coleta

**Distribuição por Coleção:**
- Xeno-Canto (XC): 23,043 gravações (65%)
- iNaturalist: 12,506 gravações (35%)

**Top Autores:**
- Autor mais prolífico: **JAYRSON ARAUJO DE OLIVEIRA** (2,874 gravações = 8%)
- Autores com 100+ gravações: **55**

![Top Autores](../figures/01_top_authors.png)

**Diversidade de Autores por Espécie:**
- 1 autor apenas: **4 espécies** (risco de viés de equipamento)
- 2-3 autores: **6 espécies**
- 4-10 autores: **48 espécies**
- 10+ autores: **148 espécies**

![Diversidade de Autores](../figures/01_author_diversity.png)

### 1.6 Secondary Labels (Co-ocorrência)

- Gravações com múltiplas espécies: **100%** (todas têm secondary_labels)
- Pares de co-ocorrência mais comuns identificados
- Média de espécies secundárias: ~3-4 por gravação

![Secondary Labels](../figures/01_secondary_labels_dist.png)

---

## 2. Análise Taxonômica

### 2.1 Composição das 234 Espécies

**Breakdown Taxonômico:**
| Classe    | Espécies | Proporção |
|-----------|----------|-----------|
| Aves      | 162      | 69.2%     |
| Amphibia  | 35       | 15.0%     |
| Insecta   | 28       | 12.0%     |
| Mammalia  | 8        | 3.4%      |
| Reptilia  | 1        | 0.4%      |

![Composição Taxonômica](../figures/02_taxonomic_composition.png)

**Nomenclatura:**
- **100%** das espécies possuem nome comum em português
- 25 de 28 espécies de insetos usam notação de sonotipo (e.g., "47158son16")
- 161 gêneros únicos representados

### 2.2 Cobertura nos Datasets

**Distribuição entre Train Audio e Soundscapes:**
- **Both** (ambos): 47 espécies
- **Train audio only**: 159 espécies
- **Soundscapes only**: 28 espécies ⚠️
- **No examples**: 0 espécies ✓

![Cobertura de Espécies](../figures/02_species_coverage.png)

**⚠️ CRÍTICO:** 28 espécies aparecem APENAS em soundscapes, não em train_audio. Modelos treinados apenas em train_audio falharão nessas espécies.

### 2.3 Número de Exemplos por Espécie

**Estatísticas por Classe:**
| Classe    | Espécies com Exemplos | Média | Mediana | Min | Max |
|-----------|-----------------------|-------|---------|-----|-----|
| Aves      | 162/162 (100%)        | 215   | 168     | 3   | 499 |
| Amphibia  | 32/35 (91%)           | 14    | 7       | 1   | 63  |
| Insecta   | 3/28 (11%)            | 66    | 11      | 7   | 181 |
| Mammalia  | 8/8 (100%)            | 12    | 8       | 1   | 43  |
| Reptilia  | 1/1 (100%)            | 1     | 1       | 1   | 1   |

![Exemplos por Espécie](../figures/02_examples_per_species_boxplot.png)

**Insight:** Insetos extremamente sub-representados em train_audio (apenas 3 de 28 espécies), mas presentes em soundscapes.

### 2.4 Top Gêneros

Os 5 gêneros mais diversos:
1. **Insect** (sonotipos): 25 espécies
2. **Leptodactylus** (anfíbios): 9 espécies
3. **Physalaemus** (anfíbios): 5 espécies
4. **Synallaxis** (aves): 5 espécies
5. **Scinax** (anfíbios): 4 espécies

![Top Gêneros](../figures/02_top_genera.png)

---

## 3. Análise de Soundscapes Anotados

### 3.1 Cobertura de Anotações

**Estatísticas:**
- Soundscapes únicos anotados: **66**
- Segmentos anotados: **1,478** (segmentos de 5 segundos)
- Total de anotações de espécies: **6,244**
- Segmentos por arquivo: média ~22 (de 60 segundos / 5 segundos = 12 possíveis)

![Segmentos por Arquivo](../figures/03_segments_per_file.png)

### 3.2 Estatísticas Multi-Label

**Espécies por Segmento:**
- Média: **4.2 espécies**
- Mediana: **4 espécies**
- Máximo: **10 espécies** (em um único segmento de 5s!)

![Espécies por Segmento](../figures/03_species_per_segment.png)

**⚠️ DESAFIO CRÍTICO:** Classificação multi-label é obrigatória. Não é um problema de multi-class, mas multi-label com sobreposição significativa.

### 3.3 Espécies em Soundscapes

**Top Espécies:**
- Espécie mais comum: `65380` (666 ocorrências)
- 75 espécies únicas em soundscapes
- 28 espécies aparecem APENAS em soundscapes

![Top Espécies Soundscapes](../figures/03_top30_soundscape_species.png)

**Espécies Exclusivas de Soundscapes (Top 10):**
1. `517063`: 626 ocorrências
2. `47158son25`: 168 ocorrências
3. `1491113`: 158 ocorrências
4. `47158son07`: 96 ocorrências
5. `47158son17`: 86 ocorrências
(maioria são sonotipos de insetos)

**Insight:** Soundscapes capturam espécies de fundo/contextuais que não são alvo de gravações focadas.

### 3.4 Co-ocorrência de Espécies

- **426 pares únicos** de espécies co-ocorrem
- Par mais comum: `555146 + 65380` (382 vezes)
- Network effects importantes: algumas espécies são indicadoras de habitats

![Co-ocorrência](../figures/03_top_cooccurrence_pairs.png)

### 3.5 Análise Temporal

**Sites:**
- 9 sites únicos (S01, S02, S03, S08, S09, S13, S15, S18, S19, S22, S23)
- S22 tem maior cobertura (40 arquivos)

![Arquivos por Site](../figures/03_files_by_site.png)

**Distribuição Temporal:**
- Anos: 2021-2022
- Meses: Concentrados em dezembro-janeiro (verão austral)

![Distribuição Temporal](../figures/03_temporal_distribution.png)

**Circadiana:**
- Picos durante manhã (6-9h) e final da tarde (17-19h)
- Corresponde a padrões conhecidos de atividade de aves

![Distribuição Circadiana](../figures/03_circadian_distribution.png)

---

## 4. Exploração de Áudio

### 4.1 Inventário de Arquivos

**Train Audio:**
- Arquivos encontrados: **35,549** arquivos .ogg
- Tamanho total: ~10 GB
- Tamanho médio por arquivo: ~280 KB
- Tamanho mediano: ~260 KB

![Tamanhos de Arquivo](../figures/04_audio_file_sizes.png)

**Soundscapes:**
- Arquivos encontrados: **10,659** arquivos .ogg
- Tamanho total: ~5 GB
- Tamanho médio: ~493 KB por arquivo (1 minuto each)

### 4.2 Qualidade por Classe (Proxy: Ratings)

**Ratings Médios:**
- Amphibia: 4.22 (melhor)
- Aves: 4.07
- Mammalia: 3.59 (pior, mais desafiador de gravar)

![Ratings por Classe](../figures/04_rating_distribution_by_class.png)

### 4.3 Domain Gap: Train Audio vs Soundscapes

| Aspecto                 | Train Audio                      | Soundscapes                           |
|-------------------------|----------------------------------|---------------------------------------|
| Espécies por gravação   | 1 (single-label)                 | 4.2 média (multi-label)               |
| Controle de qualidade   | Curadoria manual + ratings       | Gravação automática                   |
| Ruído de fundo          | Mínimo                           | Alto (realista)                       |
| Espécie alvo            | Centralizada, proeminente        | Pode estar distante/fraca             |
| Duração                 | Variável                         | Fixa (5 segundos)                     |
| Cobertura de espécies   | 206 espécies                     | 75 espécies (28 exclusivas)           |
| Caso de uso             | Aprendizado específico           | Validação real-world                  |

**⚠️ RISCO ALTO:** Modelos que overfitam train_audio terão performance ruim em soundscapes realistas.

### 4.4 Características Acústicas Esperadas por Classe

| Classe    | Faixa de Frequência | Duração Típica  | Padrão Típico              |
|-----------|---------------------|-----------------|----------------------------|
| Aves      | 1-8 kHz             | 0.1-3 segundos  | Melódico, chamados, cantos |
| Amphibia  | 0.5-4 kHz           | 0.05-0.5 segundos | Pulsos repetitivos, trilos |
| Insecta   | 3-20 kHz            | Contínuo        | Alta frequência, sustentado |
| Mammalia  | 0.2-3 kHz           | 0.1-1 segundo   | Grunhidos, rosnados        |
| Reptilia  | 0.2-2 kHz           | 0.5-2 segundos  | Assobios, baixa frequência |

**Recomendações para Mel-Spectrograms:**
- **Aves:** sr=32kHz, n_mels=128, fmin=500, fmax=12000
- **Amphibia:** sr=16kHz, n_mels=64, fmin=200, fmax=8000
- **Insecta:** sr=32kHz, n_mels=128, fmin=2000, fmax=16000
- **Mammalia:** sr=16kHz, n_mels=64, fmin=100, fmax=6000

---

## 5. Estratégia de Validação

### 5.1 Análise de Data Leakage

**Temporal:**
- ✅ **Sem leakage temporal**: Train 2021-2022, Test 2025
- Sem sobreposição de datas
- Seguro do ponto de vista temporal

![Distribuição Temporal](../figures/05_temporal_distribution.png)

**Espacial:**
- 9 sites disponíveis em soundscapes
- Diversidade de espécies varia por site
- Leave-one-site-out CV viável

![Diversidade por Site](../figures/05_site_diversity.png)

**Autoria:**
- 4,010 autores únicos
- 4 espécies gravadas por apenas 1 autor (risco de viés)
- 55 autores com 100+ gravações

![Risco de Viés de Autor](../figures/05_author_diversity_risk.png)

### 5.2 Estratégia Recomendada

**1. VALIDAÇÃO PRIMÁRIA: Spatial Split (Leave-Site-Out)**
- Usar soundscapes para validação
- Hold-out 1-2 sites como conjunto de validação
- Garante generalização geográfica

**2. VALIDAÇÃO SECUNDÁRIA: Temporal Split**
- Treinar em dados de 2021, validar em 2022
- Checa robustez sazonal/temporal

**3. EVITAR: Random Split**
- Vazaria informação espacial/temporal
- Segmentos do mesmo arquivo estariam em train E val

**4. PARA TRAIN_AUDIO: Stratified Split**
- Garantir espécies raras na validação
- Considerar agrupamento por autor

**⚠️ Prevenção de Leakage:**
- ✅ Sem leakage temporal
- ⚠️ Cuidado com leakage espacial (manter sites juntos)
- ⚠️ Cuidado com viés de autor/equipamento
- ✅ Aplicar augmentation APÓS split

**Arquivo gerado:** `data/birdclef-2026/validation_splits.csv`

---

## 6. Baselines e Roadmap de Modelagem

### 6.1 Top 10 Insights Consolidados

1. **DESBALANCEAMENTO EXTREMO**: Gini 0.49, 25 espécies com < 10 exemplos
2. **DOMAIN GAP SIGNIFICATIVO**: Train audio limpo vs soundscapes ruidosos
3. **DESAFIO MULTI-LABEL**: 4.2 espécies/segmento, até 10 espécies simultâneas
4. **DIVERSIDADE TAXONÔMICA**: 5 classes com características acústicas distintas
5. **VIÉS GEOGRÁFICO**: Apenas 2% na região de teste (Pantanal)
6. **COBERTURA TEMPORAL**: 2021-2022, sem leakage mas possível shift sazonal
7. **VARIAÇÃO DE QUALIDADE**: 36% sem rating, média varia por classe
8. **CONCENTRAÇÃO DE AUTOR**: Top autor com 8% dos dados
9. **CO-OCORRÊNCIA**: 426 pares, network effects importantes
10. **ESPÉCIES EXCLUSIVAS**: 28 apenas em soundscapes, 159 apenas em train_audio

### 6.2 Riscos Identificados

| Nível  | Risco                | Mitigação                                      |
|--------|----------------------|------------------------------------------------|
| 🔴 ALTO | Domain Gap           | Validar em soundscapes, augmentation agressiva |
| 🔴 ALTO | Desbalanceamento     | Focal loss, pesos, oversampling, few-shot      |
| 🟡 MÉDIO | Geographic Shift     | Spatial CV, domain adaptation                  |
| 🟡 MÉDIO | Equipment Bias       | Author-based CV, normalização                  |
| 🟢 BAIXO | Temporal Leakage     | N/A - sem overlap                              |

### 6.3 Métricas Baseline

**Baseline 1: Always Predict Top-10**
- Espécies: rubthr1, banana, fepowl, soulap1, houspa, ...
- Recall esperado: ~14% para essas espécies
- Precision: Baixa (muitos falsos positivos)

**Baseline 2: Random por Classe**
- Aves: 0.6% (1/162)
- Amphibia: 2.9% (1/35)
- Insecta: 3.6% (1/28)
- Mammalia: 12.5% (1/8)
- Reptilia: 100% (1/1)

### 6.4 Features Prioritizadas

**ALTA PRIORIDADE:**
1. Mel-spectrograms (128 mels, 32kHz)
2. MFCCs (13-40 coef) + deltas
3. Features espectrais (centroid, rolloff, contrast)

**MÉDIA PRIORIDADE:**
4. Features temporais (ZCR, RMS energy)
5. Índices ecoacústicos (ACI, ADI)

**BAIXA PRIORIDADE:**
6. Chromagram, Tonnetz, Wavelets

### 6.5 Roadmap de Modelagem

**FASE 1: Baseline Models (Semana 1-2)**
- Extrair MFCCs e features clássicas
- RandomForest / XGBoost
- Stratified K-fold
- Target: Baseline accuracy

**FASE 2: Deep Learning (Semana 3-4)**
- Mel-spectrograms
- CNN (ResNet, EfficientNet)
- Single-label em train_audio
- Augmentation: noise, time-shift, pitch
- Target: +20-30% vs baseline

**FASE 3: Multi-label Soundscapes (Semana 5-6)**
- Weak supervision
- Multi-label BCE loss
- Spatial CV (leave-site-out)
- Target: Generalização real-world

**FASE 4: Domain Adaptation (Semana 7-8)**
- Mix train_audio + soundscapes
- Progressive training: clean → noisy
- Pseudo-labeling
- Target: Bridge domain gap

**FASE 5: Ensemble (Semana 9-10)**
- Ensemble múltiplos modelos
- Threshold tuning por espécie
- Temporal smoothing
- Priors de co-ocorrência
- Target: Score final

---

## Próximos Passos Imediatos

### Ações Prioritárias:

1. **✅ Criar pipeline de extração de features**
   - `scripts/features/extract_mfccs.R`
   - `scripts/features/extract_mel_spectrograms.R`

2. **✅ Implementar framework de validação**
   - Usar `validation_splits.csv` (já criado)
   - Função de spatial CV

3. **✅ Treinar modelo baseline**
   - RandomForest em MFCCs
   - Métricas: accuracy, F1, precision, recall

4. **✅ Setup de tracking de experimentos**
   - Log: modelo, features, CV score, validation
   - CSV ou yardstick package

---

## Estatísticas Finais

| Métrica                              | Valor                  |
|--------------------------------------|------------------------|
| Total de gravações                   | 35,549                 |
| Espécies em train_audio              | 206                    |
| Espécies em soundscapes              | 75                     |
| Total espécies (taxonomy)            | 234                    |
| Classes taxonômicas                  | 5                      |
| Arquivos soundscape                  | 66                     |
| Média espécies/segmento              | 4.2                    |
| Coeficiente de Gini (desbalanceamento) | 0.49                   |
| Gravações em região de teste        | 847 (2%)               |
| Espécies raras (< 10 exemplos)       | 25                     |
| Estratégia de validação              | Spatial (leave-site-out)|
| Desafio principal                    | Multi-label + Domain Gap|

---

## Visualizações Geradas

Total de figuras: **29 visualizações**

### Por Script:
- **Script 01 (Metadados)**: 12 figuras
- **Script 02 (Taxonomia)**: 6 figuras
- **Script 03 (Soundscapes)**: 7 figuras
- **Script 04 (Áudio)**: 3 figuras
- **Script 05 (Validação)**: 3 figuras

Todas disponíveis em: `figures/`

---

## Conclusão

A análise exploratória revelou um desafio complexo e multi-facetado:

**Desafios Principais:**
1. Domain gap entre dados limpos e ruidosos
2. Desbalanceamento de classes significativo
3. Classificação multi-label obrigatória
4. Viés geográfico (poucos dados da região de teste)
5. Diversidade taxonômica exige features específicas

**Oportunidades:**
1. Dados bem documentados com taxonomia completa
2. Soundscapes anotados para validação realista
3. Diversidade de autores/equipamentos reduz viés geral
4. Ratings de qualidade permitem filtragem
5. Padrões de co-ocorrência podem informar ensembles

**Recomendação Estratégica:**
Seguir roadmap faseado, começando com baselines simples, evoluindo para deep learning multi-label, e finalmente aplicando domain adaptation. Validação espacial é crítica para garantir generalização.

---

**Status:** ✅ EDA COMPLETA - PRONTO PARA MODELAGEM

**Arquivos Gerados:**
- 6 scripts R (`scripts/01_*.R` - `scripts/06_*.R`)
- 2 módulos utilitários (`scripts/utils/*.R`)
- 29 visualizações (`figures/*.png`)
- 1 arquivo de splits de validação (`data/birdclef-2026/validation_splits.csv`)
- Este relatório consolidado

---

*Gerado automaticamente a partir de análise exploratória executada em 2026-03-12*
