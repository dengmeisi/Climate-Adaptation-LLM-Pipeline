# THE OPTION TO PRETEND: CORPORATE CLIMATE ADAPTATION VIA LLM ENSEMBLE
# (企业气候适应的“伪装期权”：基于大模型集成的研究)

[![Python](https://img.shields.io/badge/Python-3.12-blue)](https://www.python.org/)
[![Stata](https://img.shields.io/badge/Stata-17-darkblue)](https://www.stata.com/)
[![Ollama](https://img.shields.io/badge/Ollama-Local-orange)](https://ollama.com/)
[![Status](https://img.shields.io/badge/Status-Research%20Preview-green)]()

---

## 📖 1. OVERVIEW (项目简介)

This repository contains the replication package for the research project:
**"The Option to Pretend: Strategic Decoupling, Financial-Real Mismatch, and Asset Pricing Implications."**

We construct the **first project-level climate adaptation dataset** for Chinese A-share listed firms (2014-2023) by processing over **480,000** unstructured financial footnotes.

### 🌟 Core Features (核心特性)
* **Granularity:** Parses "Construction in Progress" (CIP) and "Development Expenditure" (DevExp) at the project level.
* **Ensemble Inference:** Utilizes a **Majority Voting Mechanism** among **Llama 3.1**, **Qwen 2.5**, and **GLM-4** to ensure classification accuracy.
* **End-to-End Pipeline:** From raw text extraction -> LLM Inference -> Panel Aggregation -> Asset Pricing Tests.

---

## 🛠️ 2. PREREQUISITES & INSTALLATION (环境依赖)

This project is developed on **Python 3.12**. Please ensure your environment meets the following requirements.

### 2.1 Python Dependencies
Install the required packages using pip:

```bash
# Data Processing & Machine Learning
pip install pandas numpy scikit-learn regex pathlib

# Visualization
pip install matplotlib seaborn tqdm

# Local LLM Inference
pip install ollama
```

### 2.2 Ollama Setup (Local LLM Environment)
We use **Ollama** for local inference to ensure data privacy and zero cost.

1.  **Download:** Visit [Ollama.com](https://ollama.com/) to install.
2.  **Pull Models:** Open your terminal (Win+R -> cmd) and run:

    ```bash
    # Main Models (Select based on your VRAM)
    ollama pull qwen2.5:7b
    ollama pull llama3.1:8b

    # Lightweight Models (For testing)
    ollama pull qwen2.5:3b
    ollama pull llama3.2:3b
    ```
3.  **Verify:** Run `ollama ps` to check status.

---

## 🏗️ 3. REPOSITORY STRUCTURE (仓库架构)

The project is organized into a clear 3-stage pipeline:

```text
Climate-Adaptation-LLM-Pipeline/
│
├── README.md                     # Project Documentation
├── .gitignore                    # Git Ignore Configuration
│
├── 01_Data_Construction/         # [Stage 1: Data Engineering]
│   ├── 1_panel_construction.ipynb   # Raw text cleaning & base panel construction
│   └── 2_construct_final_panel.ipynb # [CORE] Aggregates LLM results & generates firm-year panel
│
├── 02_LLM_Ensemble_Engine/       # [Stage 2: Inference Engine]
│   ├── 2a_inference_ollama.ipynb    # Local inference script (Auto-proxy removal included)
│   └── prompts/                     # Prompt Engineering
│       ├── prompt_CIP.txt           # Prompt for "Construction in Progress"
│       └── prompt_DevExp.txt        # Prompt for "Development Expenditure"
│
├── 03_Analysis_Visualization/    # [Stage 3: Analysis]
│   ├── 3_visualization_dashboard.ipynb # Heatmaps & distribution plots
│   └── 4_Adaptive_Gap.do           # Stata Code: Shift-Share IV & Asset Pricing Tests
│
└── sample_data/                  # [Demo Data]
    ├── input_sample_CIP.csv         # Raw input sample
    ├── input_sample_DevExp.csv      # Raw input sample
    ├── output_sample_CIP_labeled.csv    # Labeled result example
    └── output_sample_DevExp_labeled.csv # Labeled result example
```

---

## 🚀 4. USAGE GUIDE (使用指南)

### Step 1: Data Pre-processing
Run `01_Data_Construction/1_panel_construction.ipynb`.
* **Input:** Raw Excel/CSV financial reports.
* **Output:** Standardized base panel data.

### Step 2: Local LLM Inference
Run `02_LLM_Ensemble_Engine/2a_inference_ollama.ipynb`.
> **Note:** The script includes a safety feature to clear system proxies, ensuring stable localhost connections:
> ```python
> import os
> # Clear proxies to avoid VPN conflicts during local inference
> os.environ.pop("http_proxy", None)
> os.environ.pop("https_proxy", None)
> os.environ.pop("all_proxy", None)
> ```

### Step 3: Panel Aggregation (The "Clean-up")
Run `01_Data_Construction/2_construct_final_panel.ipynb`.
* **Action:** Merges LLM labels, performs `StandardScaler` / `MinMaxScaler`, and calculates the "Adaptation Gap".
* **Output:** Final Firm-Year Panel for regression.

### Step 4: Visualization & Regression
* **Python:** Run `03_Analysis_Visualization/3_visualization_dashboard.ipynb` for plots.
* **Stata:** Run `4_Adaptive_Gap.do` for causal identification.

---

## 📄 5. DATA AVAILABILITY

The `sample_data/` folder contains desensitized snippets for demonstration.
* **Source:** Annual Reports of Chinese A-share listed firms (Public).
* **Full Dataset:** The complete labeled dataset (480k+ items) will be open-sourced upon publication.

---

## ✉️ 6. CONTACT

**Author:** Meisi Deng
**Affiliation:** PhD Candidate, [Your University Name]
**Email:** [Your Email Address]

If you find this code useful, please cite:
> Deng, M. (2025). *The Option to Pretend: Strategic Decoupling in Corporate Climate Response*. Working Paper.
