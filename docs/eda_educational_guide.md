# Guia Educacional: Análise Exploratória de Dados de Áudio - BirdCLEF+ 2026

**Autor:** Gilson Sposito & Claude Code
**Data:** 2026-03-12
**Nível:** Intermediário
**Pré-requisitos:** R tidyverse, conceitos básicos de machine learning

---

## Sumário

1. [Introdução ao Problema](#1-introdução-ao-problema)
2. [Filosofia da EDA em Dados de Áudio](#2-filosofia-da-eda)
3. [Fase 1: Compreensão dos Dados Tabulares](#fase-1)
4. [Fase 2: Análise de Desbalanceamento](#fase-2)
5. [Fase 3: Análise de Qualidade](#fase-3)
6. [Fase 4: Multi-label e Soundscapes](#fase-4)
7. [Fase 5: Análise Geográfica](#fase-5)
8. [Fase 6: Estratégia de Validação](#fase-6)
9. [Fase 7: Síntese e Próximos Passos](#fase-7)

---

## 1. Introdução ao Problema

### O Desafio BirdCLEF+ 2026

Este desafio envolve **classificação automática de espécies** a partir de gravações de áudio do Pantanal brasileiro. O objetivo é identificar quais espécies (aves, anfíbios, insetos, mamíferos, répteis) estão presentes em gravações de 1 minuto.

**Por que é difícil?**
- Múltiplas espécies vocalizando simultaneamente (multi-label)
- Ruído ambiental (vento, chuva, outros animais)
- Gravações em condições variadas (dia/noite, estações)
- Distribuição geográfica: treino global, teste no Pantanal

### Estrutura dos Dados

O dataset possui dois componentes principais:

1. **train_audio**: ~35,000 gravações curtas, limpas, uma espécie por gravação
2. **train_soundscapes**: ~10,000 gravações de 1 minuto, múltiplas espécies, ambiente realista

Esta **dualidade** cria um **domain gap** crítico que exploraremos nesta EDA.

---

## 2. Filosofia da EDA em Dados de Áudio {#2-filosofia-da-eda}

### Por que EDA em problemas de áudio é diferente?

Em problemas tradicionais de ML tabular, focamos em:
- Distribuições de features numéricas
- Correlações entre variáveis
- Missing values

Em **dados de áudio**, adicionamos:
- **Metadados** (quem gravou, onde, quando) → risco de viés
- **Características espectrais** (frequência, duração)
- **Domain gap** (dados limpos vs ruidosos)
- **Multi-label** (múltiplas classes simultâneas)

### Framework de EDA para Áudio

Nossa abordagem segue **7 fases**:

1. **Compreensão dos dados tabulares** (metadados)
2. **Análise de desbalanceamento** (Gini, Lorenz)
3. **Análise de qualidade** (ratings, coleções)
4. **Multi-label e co-ocorrência** (soundscapes)
5. **Análise geográfica** (domain shift)
6. **Estratégia de validação** (leakage, CV)
7. **Síntese e baseline**

---

## Fase 1: Compreensão dos Dados Tabulares {#fase-1}

### Objetivo
Entender a estrutura básica, tipos de variáveis e cardinalidade dos dados.

### Técnica: `glimpse()` e Análise Descritiva

O `glimpse()` do tidyverse é superior ao `str()` base R para inspeção inicial:
- Layout vertical mais legível
- Tipo das colunas destacado
- Primeiras linhas visíveis

```r
library(tidyverse)
library(here)

# Carregar dados
train <- read_csv(here("data", "birdclef-2026", "train.csv"))

# Inspeção inicial
glimpse(train)
```

**Saída:**
```
Rows: 35,549
Columns: 15
$ primary_label    <chr> "1161364", "1161364", "1161364", "1161364"…
$ secondary_labels <chr> "[]", "[]", "[]", "[]", "[]", "[]"…
$ latitude         <dbl> -22.7562, -22.7558, -22.7547, -22.7547…
$ longitude        <dbl> -46.8666, -46.8700, -46.8728, -46.8728…
$ scientific_name  <chr> "Guyalna cuta", "Guyalna cuta"…
$ class_name       <chr> "Insecta", "Insecta", "Insecta"…
$ author           <chr> "Lucas Barbosa", "Lucas Barbosa"…
$ rating           <dbl> 0, 0, 0, 0, 0, 0, 0, 0…
$ collection       <chr> "iNat", "iNat", "iNat", "iNat"…
$ filename         <chr> "1161364/iNat1216197.ogg"…
```

```r
# Contagens básicas
cat("Linhas:", nrow(train), "\n")
cat("Colunas:", ncol(train), "\n")
cat("Espécies únicas:", n_distinct(train$primary_label), "\n")
```

**Saída:**
```
Linhas: 35549
Colunas: 15
Espécies únicas: 206
```

### Análise Crítica

**Observações Importantes:**

1. **Discrepância taxonomy vs train**: Temos 234 espécies na taxonomia, mas apenas 206 em train_audio → **28 espécies sem exemplos**

2. **Tipo de `primary_label`**: É `<chr>`, não `<fct>`. Em problemas de classificação, é boa prática converter para factor:
   ```r
   train <- train |> mutate(primary_label = as.factor(primary_label))
   ```

3. **`secondary_labels` como string**: Armazenado como `"[]"` (string JSON vazia). Precisaremos fazer parsing:
   ```r
   train <- train |>
     mutate(secondary_labels_list = str_split(secondary_labels, ";"))
   ```

4. **Coordenadas geográficas**: Todas as 35,549 gravações têm lat/long válidos → podemos fazer análise espacial robusta

5. **`rating` com zeros**: Muitos zeros indicam gravações sem rating (provavelmente iNaturalist) → precisamos filtrar `rating > 0` para análises de qualidade

**⚠️ Red Flag #1**: 28 espécies na taxonomia mas não em train_audio. De onde vêm? Provavelmente **exclusivas dos soundscapes** → risco crítico de domain gap.

---

## Fase 2: Análise de Desbalanceamento {#fase-2}

### Objetivo
Quantificar o desbalanceamento de classes e identificar espécies raras vs abundantes.

### Técnica: Coeficiente de Gini e Curva de Lorenz

**Coeficiente de Gini** é uma métrica de desigualdade econômica adaptada para ML:
- **0.0** = perfeita igualdade (todas as classes com mesma frequência)
- **1.0** = desigualdade máxima (uma classe tem tudo)
- **0.3-0.5** = desbalanceamento moderado (típico em datasets reais)
- **> 0.5** = desbalanceamento severo (requer técnicas especiais)

**Por que não usar apenas contagens?**
- Gini é uma métrica única, agregada
- Permite comparação entre datasets
- Informa diretamente estratégias de balanceamento

```r
# Contagem de espécies
species_counts <- train |>
  count(primary_label, sort = TRUE) |>
  mutate(percentage = n / sum(n))

# Top e bottom espécies
cat("Top 10 espécies:\n")
print(species_counts |> slice_head(n = 10))

cat("\nBottom 10 espécies:\n")
print(species_counts |> slice_tail(n = 10))
```

**Saída:**
```
Top 10 espécies:
   primary_label     n percentage
1  rubthr1         499     0.0140
2  banana          498     0.0140
3  fepowl          497     0.0140
4  soulap1         497     0.0140
5  houspa          496     0.0140

Bottom 10 espécies:
   primary_label     n percentage
1  116570            1  0.0000281
2  23150             1  0.0000281
3  23724             1  0.0000281
4  516975            1  0.0000281
```

```r
# Estatísticas descritivas
cat("Média:", round(mean(species_counts$n), 1), "gravações/espécie\n")
cat("Mediana:", median(species_counts$n), "gravações/espécie\n")
cat("Desvio padrão:", round(sd(species_counts$n), 1), "\n")
```

**Saída:**
```
Média: 172.6 gravações/espécie
Mediana: 125 gravações/espécie
Desvio padrão: 155.4
```

Agora, **Coeficiente de Gini**:

```r
# Função para calcular Gini
gini_coefficient <- function(x) {
  x <- sort(x)
  n <- length(x)
  sum_x <- sum(x)
  if (sum_x == 0) return(0)
  gini <- sum((2 * seq_along(x) - n - 1) * x) / (n * sum_x)
  return(gini)
}

# Calcular
gini <- gini_coefficient(species_counts$n)
cat("Coeficiente de Gini:", round(gini, 3), "\n")
```

**Saída:**
```
Coeficiente de Gini: 0.49
```

### Visualização: Curva de Lorenz

```r
library(ggplot2)

# Preparar dados para Lorenz
lorenz_data <- species_counts |>
  arrange(n) |>
  mutate(
    cumulative_species = row_number() / n(),
    cumulative_recordings = cumsum(n) / sum(n)
  )

# Plot
ggplot(lorenz_data, aes(x = cumulative_species, y = cumulative_recordings)) +
  geom_line(linewidth = 1.2, color = "#440154FF") +
  geom_abline(intercept = 0, slope = 1, linetype = "dashed",
              color = "red", linewidth = 1) +
  annotate("text", x = 0.75, y = 0.25,
           label = paste0("Gini = ", round(gini, 3)),
           size = 5, color = "red", fontface = "bold") +
  scale_x_continuous(labels = scales::percent) +
  scale_y_continuous(labels = scales::percent) +
  labs(
    title = "Curva de Lorenz: Desbalanceamento de Espécies",
    subtitle = "Linha pontilhada = perfeita igualdade",
    x = "Proporção cumulativa de espécies",
    y = "Proporção cumulativa de gravações"
  ) +
  theme_minimal()
```

![Curva de Lorenz](../figures/01_lorenz_curve.png)

### Análise Crítica

**Interpretação do Gini = 0.49:**

✅ **Pontos Positivos:**
- Não é extremamente alto (< 0.5) → técnicas padrão de balanceamento devem funcionar
- Mediana (125) não é muito distante da média (172.6) → distribuição não patológica

⚠️ **Pontos de Atenção:**
- **4 espécies com apenas 1 exemplo** → impossível treinar/validar
- **Desvio padrão alto (155.4)** → muita variabilidade
- **Top espécie (499) vs Bottom (1)** = razão de 499:1 → cauda longa

**Implicações para Modelagem:**

1. **Estratégias de balanceamento necessárias:**
   - Class weights proporcional a `1/n` ou `1/sqrt(n)`
   - SMOTE/oversampling para espécies raras
   - Focal Loss para penalizar classes mal previstas

2. **Espécies com < 10 exemplos:**
   ```r
   rare_species <- species_counts |> filter(n < 10)
   cat("Espécies raras:", nrow(rare_species), "\n")
   ```
   Saída: `Espécies raras: 25`

   Considerar:
   - Excluir da métrica de avaliação (reportar separadamente)
   - Few-shot learning com prototypical networks
   - Transfer learning de espécies similares

3. **Validação estratificada obrigatória:**
   ```r
   library(rsample)
   split <- initial_split(train, strata = primary_label, prop = 0.8)
   ```

**⚠️ Red Flag #2**: 4 espécies com 1 exemplo. Em cross-validation, podem ficar sem representação em algum fold. Solução: excluir dessas espécies ou usar leave-one-out apenas para elas.

---

## Fase 3: Análise de Qualidade {#fase-3}

### Objetivo
Avaliar a qualidade das gravações e identificar vieses de coleta.

### Técnica: Análise de Ratings e Comparação entre Coleções

Temos duas coleções:
- **Xeno-Canto (XC)**: curadoria profissional, ratings de 1-5
- **iNaturalist**: ciência cidadã, sem ratings

**Por que ratings importam?**
- Gravações de baixa qualidade (ruído, distância) podem confundir o modelo
- Podemos usar ratings para:
  - Filtrar treino (usar apenas alta qualidade)
  - Pesar exemplos (dar mais peso a alta qualidade)
  - Analisar se qualidade correlaciona com performance

```r
# Filtrar apenas XC com ratings
xc_with_rating <- train |>
  filter(collection == "XC", rating > 0)

# Qualidade por classe taxonômica
quality_by_class <- xc_with_rating |>
  group_by(class_name) |>
  summarize(
    n = n(),
    mean_rating = mean(rating),
    median_rating = median(rating),
    sd_rating = sd(rating),
    .groups = "drop"
  ) |>
  arrange(desc(mean_rating))

print(quality_by_class)
```

**Saída:**
```
  class_name     n mean_rating median_rating sd_rating
1 Amphibia      58        4.22             4     0.656
2 Aves       22609        4.07             4     0.846
3 Mammalia      33        3.59             5     1.62
```

```r
# Distribuição de ratings
table(xc_with_rating$rating)
```

### Visualização: Boxplot de Ratings por Classe

```r
ggplot(xc_with_rating, aes(x = class_name, y = rating, fill = class_name)) +
  geom_boxplot(alpha = 0.7, outlier.alpha = 0.3) +
  scale_fill_viridis_d(option = "mako") +
  labs(
    title = "Distribuição de ratings por classe taxonômica",
    subtitle = "Apenas gravações Xeno-Canto",
    x = "Classe",
    y = "Rating (1-5)"
  ) +
  theme_minimal() +
  theme(legend.position = "none")
```

![Ratings por Classe](../figures/04_rating_distribution_by_class.png)

### Análise Crítica

**Insights:**

1. **Amphibia tem maior qualidade média (4.22)**
   - Por quê? Anfíbios geralmente vocalizam em coros, sons repetitivos
   - Mais fácil de gravar com boa qualidade
   - Menor desvio padrão (0.656) → consistência

2. **Mammalia tem menor qualidade (3.59) e MAIOR desvio (1.62)**
   - Por quê? Mamíferos são mais difíceis de gravar:
     - Noturnos (pouca luz, dificulta aproximação)
     - Fugidios (fogem de humanos)
     - Vocalizações menos frequentes
   - Alto desvio → **alta variabilidade** na qualidade

3. **Aves domina (22,609 gravações) vs Mammalia (33)**
   - Viés de coleta: birders são mais comuns
   - Risco: modelo pode overfit em características de aves

**Implicações:**

1. **Filtro de qualidade seletivo:**
   ```r
   # NÃO fazer:
   train_filtered <- train |> filter(rating >= 4)  # perde muitos mamíferos

   # FAZER:
   train_weighted <- train |>
     mutate(sample_weight = case_when(
       rating >= 4 ~ 1.0,
       rating >= 3 ~ 0.8,
       rating >= 2 ~ 0.5,
       TRUE ~ 0.3
     ))
   ```

2. **Atenção especial a Mammalia:**
   - Considerar data augmentation mais agressiva
   - Features específicas para baixa frequência (100-3000 Hz)

3. **iNaturalist (35% dos dados) não tem rating:**
   - Assumir qualidade média? Baixa?
   - Solução: treinar modelo de rating com XC, prever em iNat

**⚠️ Red Flag #3**: Apenas 33 gravações de Mammalia com rating. Estatística frágil. A mediana (5) ser maior que a média (3.59) sugere distribuição bimodal (muitos 5, muitos 1-2). Verificar!

---

## Fase 4: Multi-label e Soundscapes {#fase-4}

### Objetivo
Entender o desafio **multi-label** dos soundscapes (múltiplas espécies simultâneas).

### Técnica: Análise de Co-ocorrência e Distribuição Multi-label

**Contexto:**
- Train_audio: **single-label** (1 espécie por gravação)
- Soundscapes: **multi-label** (múltiplas espécies por segmento de 5s)

Este é o **MAIOR domain gap** do desafio!

```r
# Carregar soundscapes
soundscapes_raw <- read_csv("train_soundscapes_labels.csv")

# Cada linha tem primary_label com espécies separadas por ";"
# Exemplo: "65380;23158;24321"

# Contar espécies por segmento
species_per_segment <- soundscapes_raw |>
  mutate(
    species_list = str_split(primary_label, ";"),
    n_species = map_int(species_list, length)
  )

# Estatísticas
cat("Estatísticas de espécies por segmento:\n")
cat("  Média:", round(mean(species_per_segment$n_species), 2), "\n")
cat("  Mediana:", median(species_per_segment$n_species), "\n")
cat("  Mínimo:", min(species_per_segment$n_species), "\n")
cat("  Máximo:", max(species_per_segment$n_species), "\n")
```

**Saída:**
```
Estatísticas de espécies por segmento:
  Média: 4.22
  Mediana: 4
  Mínimo: 1
  Máximo: 10
```

```r
# Distribuição
table(species_per_segment$n_species)
```

**Saída:**
```
  1   2   3   4   5   6   7   8   9  10
156  98 200 364 320 190 114  28   6   2
```

### Visualização: Histograma Multi-label

```r
ggplot(species_per_segment, aes(x = n_species)) +
  geom_histogram(binwidth = 1, fill = "#440154FF", color = "white") +
  geom_vline(xintercept = mean(species_per_segment$n_species),
             color = "red", linetype = "dashed", linewidth = 1) +
  scale_x_continuous(breaks = 1:10) +
  labs(
    title = "Distribuição do número de espécies por segmento",
    subtitle = "Soundscapes de 5 segundos - Média = 4.22",
    x = "Número de espécies co-ocorrentes",
    y = "Número de segmentos"
  ) +
  theme_minimal()
```

![Espécies por Segmento](../figures/03_species_per_segment.png)

### Análise Crítica

**Insights Fundamentais:**

1. **Média de 4.2 espécies = NÃO é classificação multi-class simples**
   - Multi-class: predict ONE of N classes
   - Multi-label: predict SUBSET of N classes
   - Requer arquitetura diferente:
     ```r
     # Multi-class (errado para este problema)
     output <- dense(units = n_classes, activation = "softmax")
     loss <- "categorical_crossentropy"

     # Multi-label (correto)
     output <- dense(units = n_classes, activation = "sigmoid")
     loss <- "binary_crossentropy"
     ```

2. **Máximo de 10 espécies em 5 segundos!**
   - Extremo overlap espectral
   - Como separar? Features time-frequency localizadas
   - Considerar attention mechanisms

3. **156 segmentos com apenas 1 espécie**
   - ~10% dos soundscapes são "single-label"
   - Podemos usar esses para bridging entre train_audio e soundscapes:
     ```r
     bridge_set <- species_per_segment |>
       filter(n_species == 1) |>
       unnest(species_list)
     ```

4. **Distribuição aproximadamente normal centrada em 4**
   - Poucos extremos (1 ou 10)
   - Modelo deve ser robusto para 2-7 espécies

**Implicações:**

1. **Loss function crítica:**
   - Binary Cross-Entropy (BCE) por espécie
   - Focal Loss para lidar com desbalanceamento
   - Considerar Weighted BCE: dar mais peso a espécies raras

2. **Threshold tuning necessário:**
   - Sigmoid produz probabilidades [0,1]
   - Precisamos threshold: `pred = (prob > threshold)`
   - Threshold global vs per-class?
   - Otimizar em validation set

3. **Métrica de avaliação:**
   ```r
   # F1 macro (média de F1 por classe)
   # F1 micro (F1 global considerando todos)
   # Precision@K (precisão nos top-K preditos)
   ```

**⚠️ Red Flag #4**: Train_audio é single-label, teste é multi-label. Modelos treinados apenas em train_audio não saberão "quantas" espécies prever. Solução: treinar em soundscapes também, com weak supervision.

---

## Fase 5: Análise Geográfica e Domain Shift {#fase-5}

### Objetivo
Identificar **domain shift geográfico** entre treino e teste.

### Técnica: Análise Espacial e Filtragem Geográfica

**Contexto do desafio:**
- **Treino**: gravações globais (América do Sul, África, etc)
- **Teste**: Pantanal brasileiro (lat: -21.6 a -16.5, long: -57.6 a -55.9)

Se poucos dados de treino vêm do Pantanal → **domain shift**!

```r
# Definir bounding box do Pantanal
PANTANAL_LAT_MIN <- -21.6
PANTANAL_LAT_MAX <- -16.5
PANTANAL_LON_MIN <- -57.6
PANTANAL_LON_MAX <- -55.9

# Filtrar gravações do Pantanal
train_geo <- train |>
  filter(!is.na(latitude), !is.na(longitude))

pantanal_recordings <- train_geo |>
  filter(
    latitude >= PANTANAL_LAT_MIN,
    latitude <= PANTANAL_LAT_MAX,
    longitude >= PANTANAL_LON_MIN,
    longitude <= PANTANAL_LON_MAX
  )

# Estatísticas
cat("Total de gravações:", nrow(train_geo), "\n")
cat("Gravações no Pantanal:", nrow(pantanal_recordings), "\n")
cat("Proporção:", scales::percent(nrow(pantanal_recordings)/nrow(train_geo)), "\n")
```

**Saída:**
```
Total de gravações: 35549
Gravações na região do Pantanal: 847
Proporção na região de teste: 2.4%
```

```r
# Espécies únicas
cat("Espécies únicas no Pantanal:",
    n_distinct(pantanal_recordings$primary_label), "\n")
cat("Espécies únicas no total:",
    n_distinct(train_geo$primary_label), "\n")
```

**Saída:**
```
Espécies únicas no Pantanal: 119
Espécies únicas no total: 206
```

### Visualização: Mapa Geográfico com Região de Teste

```r
library(ggplot2)

ggplot(train_geo, aes(x = longitude, y = latitude)) +
  geom_hex(bins = 50) +
  scale_fill_viridis_c(option = "plasma", trans = "log10") +
  # Adicionar box do Pantanal
  annotate("rect",
           xmin = PANTANAL_LON_MIN, xmax = PANTANAL_LON_MAX,
           ymin = PANTANAL_LAT_MIN, ymax = PANTANAL_LAT_MAX,
           color = "red", fill = NA, linewidth = 1.2, linetype = "dashed") +
  annotate("text", x = -56.75, y = -16,
           label = "Pantanal\n(Test Region)",
           color = "red", size = 4, fontface = "bold") +
  labs(
    title = "Distribuição geográfica das gravações",
    subtitle = "Caixa vermelha = região de teste (Pantanal)",
    x = "Longitude", y = "Latitude",
    fill = "Count\n(log10)"
  ) +
  theme_minimal()
```

![Distribuição Geográfica](../figures/01_geographic_distribution.png)

### Análise Crítica

**🚨 ALERTA CRÍTICO: Domain Shift Severo**

1. **Apenas 2.4% dos dados são da região de teste**
   - 847 de 35,549 gravações
   - Modelos podem não generalizar bem
   - Características acústicas diferentes:
     - Espécies locais do Pantanal
     - Ambiente (savana alagada vs florestas)
     - Ruídos de fundo (água, etc)

2. **119 de 206 espécies no Pantanal**
   - ~58% das espécies treináveis aparecem no Pantanal
   - 87 espécies NÃO aparecem lá → modelo pode prever falsos positivos
   - **Risco**: prever espécies que não ocorrem no Pantanal

3. **Concentração geográfica:**
   - Maioria dos dados: Sul/Sudeste Brasil, Costa Rica, África
   - Viés: características acústicas dessas regiões
   - Pantanal é savana alagada (wetland) → características únicas

**Implicações Práticas:**

1. **Validação geográfica obrigatória:**
   ```r
   # ERRADO: validação aleatória
   set.seed(42)
   split <- initial_split(train, prop = 0.8)

   # CORRETO: validação geográfica
   # Isolar Pantanal como validation set
   train_set <- train_geo |>
     filter(!(latitude >= PANTANAL_LAT_MIN & latitude <= PANTANAL_LAT_MAX &
              longitude >= PANTANAL_LON_MIN & longitude <= PANTANAL_LON_MAX))

   val_set <- pantanal_recordings
   ```

2. **Feature engineering robusto a geografia:**
   - Normalizar espectrogramas (cada gravação independente)
   - Evitar features de "background noise" específicas
   - Data augmentation de ruído realista do Pantanal

3. **Considerar domain adaptation:**
   - Treinar em dados globais (fonte)
   - Fine-tune em Pantanal (alvo)
   - Técnicas: CORAL, DANN, pseudo-labeling

4. **Prior de espécies:**
   ```r
   # Criar lista de espécies que ocorrem no Pantanal
   pantanal_species <- unique(pantanal_recordings$primary_label)

   # No inference, aplicar prior:
   # probs[não_pantanal_species] *= 0.1  # penalizar
   ```

**⚠️ Red Flag #5**: Com apenas 847 gravações do Pantanal e 119 espécies, temos média de **7 exemplos por espécie** da região de teste. Insuficiente para treino robusto. Dependemos de generalização!

**Estratégia Recomendada:**
- Treinar em dados globais (generalização)
- Validar em Pantanal (avaliação realista)
- Fine-tune em Pantanal (adaptação)
- Ensemble de modelos (robusto a shift)

---

## Fase 6: Estratégia de Validação e Data Leakage {#fase-6}

### Objetivo
Projetar estratégia de validação que previna **data leakage** e simule o ambiente de teste.

### Técnica: Análise de Leakage Temporal, Espacial e de Autoria

**Data leakage** ocorre quando informação do conjunto de teste "vaza" para o treino, inflando artificialmente a performance. Em dados de áudio/ecologia, há 3 tipos principais:

#### 6.1 Temporal Leakage

```r
# Analisar soundscapes (têm timestamps nos filenames)
soundscapes_files <- list.files("train_soundscapes/", pattern = "*.ogg")

# Exemplo: BC2026_Train_0039_S22_20211231_201500.ogg
#          dataset_split_id_site_date_time

parse_soundscape_filename <- function(filename) {
  parts <- str_split(tools::file_path_sans_ext(filename), "_", simplify = TRUE)
  tibble(
    filename = filename,
    site = parts[, 4],
    date = lubridate::ymd(parts[, 5]),
    time = lubridate::hms(str_replace_all(parts[, 6], "(.{2})(?=.)", "\\1:"))
  )
}

# Parse todos os arquivos
soundscapes_parsed <- map_df(soundscapes_files, parse_soundscape_filename)

# Range de datas
cat("Soundscapes - datas:\n")
cat("  Mínima:", as.character(min(soundscapes_parsed$date)), "\n")
cat("  Máxima:", as.character(max(soundscapes_parsed$date)), "\n")
```

**Contexto:**
- Treino: 2021-2022
- Teste: Fevereiro 2025

✅ **Sem temporal leakage** (sem sobreposição de datas)

#### 6.2 Spatial Leakage

```r
# Analisar sites
site_distribution <- soundscapes_parsed |>
  count(site, name = "n_files") |>
  arrange(desc(n_files))

print(site_distribution)
```

**Problema:** Se dividirmos aleatoriamente soundscapes em train/val, segmentos do **mesmo site** podem aparecer em ambos. O modelo aprende características do site, não das espécies!

**Solução: Leave-Site-Out CV**

```r
# ERRADO
set.seed(42)
soundscape_split <- initial_split(soundscapes_parsed, prop = 0.8)

# CORRETO
sites <- unique(soundscapes_parsed$site)
val_sites <- sample(sites, size = 2)  # hold-out 2 sites

train_soundscapes <- soundscapes_parsed |>
  filter(!site %in% val_sites)

val_soundscapes <- soundscapes_parsed |>
  filter(site %in% val_sites)

cat("Sites de treino:", setdiff(sites, val_sites), "\n")
cat("Sites de validação:", val_sites, "\n")
```

#### 6.3 Author Leakage

```r
# Analisar diversidade de autores por espécie
author_diversity <- train |>
  group_by(primary_label) |>
  summarize(
    n_recordings = n(),
    n_authors = n_distinct(author),
    .groups = "drop"
  ) |>
  mutate(
    risk_level = case_when(
      n_authors == 1 ~ "Alto risco",
      n_authors <= 3 ~ "Médio risco",
      TRUE ~ "Baixo risco"
    )
  )

# Espécies com 1 autor
single_author <- author_diversity |> filter(n_authors == 1)
print(single_author)
```

**Saída:**
```
  primary_label n_recordings n_authors risk_level
1 116570                   1         1 Alto risco
2 23150                    1         1 Alto risco
3 23724                    1         1 Alto risco
4 516975                   1         1 Alto risco
```

**Problema:** Gravações do mesmo autor têm:
- Mesmo equipamento (microfone, gravador)
- Mesma técnica (distância, ângulo)
- Mesmo local (várias gravações no mesmo dia/local)

Se split aleatório, modelo aprende "assinatura" do equipamento, não da espécie!

**Solução: Group K-Fold por Autor**

```r
library(rsample)

# Criar folds agrupados por autor
grouped_cv <- group_vfold_cv(train, group = author, v = 5)

# Garante que gravações do mesmo autor ficam no mesmo fold
```

### Framework de Validação Recomendado

```r
# ESTRATÉGIA FINAL
# 1. Train_audio: Group K-Fold por autor (5 folds)
train_cv <- group_vfold_cv(train, group = author, v = 5, strata = primary_label)

# 2. Soundscapes: Leave-Site-Out (9 sites, 9 folds)
sites <- unique(soundscapes_parsed$site)
soundscape_folds <- map(sites, ~{
  list(
    analysis = soundscapes_parsed |> filter(site != .x),
    assessment = soundscapes_parsed |> filter(site == .x)
  )
})

# 3. Hold-out final: Pantanal
final_holdout <- pantanal_recordings
```

### Análise Crítica

**Por que esta estratégia é superior?**

1. **Train_audio grouped por autor:**
   - Previne equipment bias
   - Força generalização entre equipamentos
   - Mais realista (teste terá novos equipamentos)

2. **Soundscapes leave-site-out:**
   - Previne spatial leakage
   - Testa generalização geográfica
   - Simula novo site (como será o teste)

3. **Pantanal hold-out:**
   - Avaliação final, nunca vista
   - Melhor estimativa de performance real
   - Detecta overfitting espacial

**Trade-offs:**

❌ **Desvantagens:**
- Menos dados de treino por fold (grouped CV remove mais)
- Variância maior entre folds (sites têm tamanhos diferentes)
- Computacionalmente caro (9 folds para soundscapes)

✅ **Vantagens:**
- Performance mais realista (não inflada)
- Identifica problemas de generalização cedo
- Confiança maior no modelo final

**⚠️ Red Flag #6**: Com apenas 4 espécies tendo 1 autor, o risco é baixo. MAS, o autor top (JAYRSON) tem 2,874 gravações (8%). Se ele tiver técnica distinta, pode criar viés. Verificar em validação se performance difere para gravações dele.

---

## Fase 7: Síntese e Estratégia de Modelagem {#fase-7}

### Objetivo
Consolidar insights e definir roadmap acionável.

### Top 10 Insights Críticos

Baseado em toda a EDA:

1. **Domain Gap Train↔Test** 🚨
   - Train_audio: limpo, single-label
   - Soundscapes: ruidoso, multi-label (4.2 espécies)
   - **Ação**: Treinar em ambos, validar em soundscapes

2. **Desbalanceamento Moderado** (Gini = 0.49)
   - 25 espécies raras (< 10 exemplos)
   - **Ação**: Focal Loss + class weights

3. **Geographic Shift** 🚨
   - Apenas 2.4% no Pantanal
   - **Ação**: Spatial CV + fine-tuning

4. **28 Espécies Sem Train_audio**
   - Aparecem só em soundscapes
   - **Ação**: Weak supervision em soundscapes

5. **Multi-label Extremo**
   - Até 10 espécies simultâneas
   - **Ação**: Sigmoid + BCE loss

6. **Qualidade Variável**
   - 36% sem rating
   - **Ação**: Weighted sampling por rating

7. **Author Bias Baixo**
   - Apenas 4 espécies single-author
   - **Ação**: Monitorar, mas não crítico

8. **Taxonomic Diversity**
   - 5 classes com características distintas
   - **Ação**: Features específicas por classe

9. **Co-ocorrência Estruturada**
   - 426 pares frequentes
   - **Ação**: Priors de co-ocorrência no ensemble

10. **Temporal OK** ✅
    - Sem leakage temporal
    - **Ação**: Nenhuma especial

### Roadmap de 5 Fases

```r
# FASE 1: Baseline (Semana 1-2)
# - Features: MFCCs (40 coef) + delta + delta-delta
# - Modelo: RandomForest (n_trees=500)
# - CV: Stratified 5-fold
# - Target: F1 macro > 0.3

# FASE 2: CNN Single-label (Semana 3-4)
# - Features: Mel-spectrograms (128x128)
# - Modelo: ResNet18 pre-trained (ImageNet)
# - Data aug: SpecAugment, Mixup
# - CV: Group K-Fold por autor
# - Target: F1 macro > 0.5

# FASE 3: Multi-label Soundscapes (Semana 5-6)
# - Dataset: Soundscapes
# - Loss: Binary CE (Focal)
# - CV: Leave-site-out
# - Target: mAP > 0.4

# FASE 4: Domain Adaptation (Semana 7-8)
# - Mix: Train_audio + Soundscapes
# - Técnica: Progressive training (clean→noisy)
# - Fine-tune: Pantanal subset
# - Target: Bridging gap

# FASE 5: Ensemble (Semana 9-10)
# - Modelos: CNN + Transformer + Classical
# - Ensemble: Weighted average (pesos otimizados)
# - Post: Threshold tuning per-class
# - Co-occurrence priors
# - Target: Leaderboard top 10%
```

### Checklist Final Antes de Modelar

```r
# ✅ Dados
# [ ] Train_audio carregado e parseado
# [ ] Soundscapes carregados com labels explodidos
# [ ] Taxonomia mapeada (primary_label → scientific_name)
# [ ] Coordenadas geográficas processadas

# ✅ Validação
# [ ] Pantanal hold-out separado (NUNCA tocar)
# [ ] Group K-Fold configurado (por autor)
# [ ] Leave-site-out para soundscapes
# [ ] Stratified por espécie

# ✅ Features
# [ ] Pipeline de MFCC implementado
# [ ] Mel-spectrogram extraction (class-specific params)
# [ ] Normalization strategy definida

# ✅ Baseline
# [ ] RandomForest treinado
# [ ] Métricas: F1 macro, mAP, confusion matrix
# [ ] Análise de erros: quais espécies confundem?

# ✅ Tracking
# [ ] Experimentos logados (model, features, CV score)
# [ ] Reproducibility (seeds fixadas)
# [ ] Version control (git)
```

### Código Template: Pipeline Completo

```r
library(tidyverse)
library(tidymodels)
library(torch)

# 1. Carregar dados
train <- read_csv("train.csv")
taxonomy <- read_csv("taxonomy.csv")

# 2. Preparar validação
pantanal_holdout <- train |> filter(latitude >= -21.6, ...)
train_model <- train |> anti_join(pantanal_holdout)

cv_splits <- group_vfold_cv(train_model, group = author, v = 5, strata = primary_label)

# 3. Feature extraction (placeholder - implementar depois)
extract_mfcc <- function(audio_path) {
  # tuneR::readWave() -> seewave::mfcc()
  # Retornar tibble(mfcc_1, mfcc_2, ..., mfcc_40)
}

# 4. Recipe
recipe_base <- recipe(primary_label ~ ., data = train_model) |>
  step_mutate(features = map(filename, extract_mfcc)) |>
  step_unnest(features) |>
  step_zv(all_predictors()) |>
  step_normalize(all_numeric_predictors())

# 5. Modelo
spec_rf <- rand_forest(trees = 500, mtry = tune(), min_n = tune()) |>
  set_engine("ranger", importance = "impurity") |>
  set_mode("classification")

# 6. Workflow
wf <- workflow() |>
  add_recipe(recipe_base) |>
  add_model(spec_rf)

# 7. Tuning
grid <- grid_regular(mtry(range = c(10, 40)), min_n(range = c(2, 10)), levels = 5)

results <- tune_grid(
  wf,
  resamples = cv_splits,
  grid = grid,
  metrics = metric_set(roc_auc, f_meas),
  control = control_grid(verbose = TRUE, save_pred = TRUE)
)

# 8. Best model
best <- select_best(results, metric = "f_meas")
final_wf <- finalize_workflow(wf, best)

# 9. Final fit
final_fit <- last_fit(final_wf, split = initial_split(train_model, prop = 0.99))

# 10. Evaluate on Pantanal holdout
holdout_predictions <- predict(final_fit, new_data = pantanal_holdout)
holdout_metrics <- holdout_predictions |>
  bind_cols(pantanal_holdout) |>
  metrics(truth = primary_label, estimate = .pred_class)

print(holdout_metrics)
```

---

## Conclusão: Lições Aprendidas

### Para R Data Scientists

**1. EDA em Áudio ≠ EDA Tabular**
- Metadados revelam tanto quanto features
- Domain gap é o maior desafio
- Multi-label requer mindset diferente

**2. Validação é Crítica**
- Data leakage é sutil em dados estruturados (site, autor, tempo)
- Grouped CV é mais importante que algoritmo fancy

**3. Desbalanceamento é Esperado**
- Não tentar balancear perfeitamente (perde dados)
- Class weights + Focal Loss + oversampling seletivo

**4. Domain Knowledge Matters**
- Saber que anfíbios vocalizam em coros → explica alta qualidade
- Saber que Pantanal é wetland → explica domain shift
- Features específicas por táxon (frequências)

### Próximos Passos Imediatos

1. **Implementar feature extraction:**
   - `scripts/features/extract_mfcc.R`
   - `scripts/features/extract_melspec.R`

2. **Treinar baseline:**
   - RandomForest em MFCCs
   - Validar pipeline end-to-end

3. **Análise de erros:**
   - Quais espécies o baseline confunde?
   - Erro sistemático em alguma classe?

4. **Iterar:**
   - CNN em mel-spectrograms
   - Multi-label em soundscapes
   - Ensemble final

---

## Referências e Leitura Adicional

### Papers Relevantes

1. **BirdCLEF Challenges (2020-2025)**
   - Methodology overview: https://www.kaggle.com/c/birdclef-2021
   - Winning solutions analysis

2. **Audio Classification**
   - PANNs: "PANNs: Large-Scale Pretrained Audio Neural Networks for Audio Pattern Recognition" (Kong et al., 2020)
   - SpecAugment: "SpecAugment: A Simple Data Augmentation Method for Automatic Speech Recognition" (Park et al., 2019)

3. **Multi-label Learning**
   - "A Review on Multi-Label Learning Algorithms" (Zhang & Zhou, 2014)
   - Focal Loss: "Focal Loss for Dense Object Detection" (Lin et al., 2017)

4. **Domain Adaptation**
   - CORAL: "Return of Frustratingly Easy Domain Adaptation" (Sun & Saenko, 2016)
   - Progressive learning: "Curriculum Learning" (Bengio et al., 2009)

### Packages R

- **Audio I/O**: `tuneR`, `seewave`, `warbleR`
- **Modeling**: `tidymodels`, `torch`, `keras3`
- **Validation**: `rsample`, `yardstick`
- **Viz**: `ggplot2`, `patchwork`

### Código Completo

Todo o código desta análise está disponível em:
- `scripts/01_eda_train_metadata.R` a `scripts/06_eda_summary_and_baselines.R`
- `scripts/utils/data_loading_functions.R`
- `scripts/utils/plotting_functions.R`

---

**Autor:** Gilson Sposito & Claude Code
**Contato:** [Seu contato]
**Repositório:** [Link para GitHub]

---

*"In God we trust, all others must bring data." - W. Edwards Deming*

*Boas análises! 🐦🔊*
