# LDOS Calculation for Full-Shell Hybrid Nanowires

**Workshop Tutorial | Villard-de-Lans (Grenoble), February 2026**

This repository demonstrates the calculation of Local Density of States (LDOS) at the edge of a semi-infinite InAs/Al full-shell hybrid nanowire under magnetic field, using [Quantica.jl](https://github.com/pablosanjose/Quantica.jl) and [FullShell.jl](https://github.com/CarlosP24/FullShell.jl). This tutorial is based on a simplified version of [FullShell.jl](https://github.com/CarlosP24/FullShell.jl), focusing on the most simple nanowire model.

> A calculation like this was used for the theory figures in [Phys. Rev. Lett. 134, 206302 (2025)](https://link.aps.org/doi/10.1103/PhysRevLett.134.206302) | [arXiv:2501.05419](https://arxiv.org/abs/2501.05419)

> Other relevant publications: 
> - [Phys. Rev. B 107, 155423 (2023)](https://journals.aps.org/prb/abstract/10.1103/PhysRevB.107.155423) | [arXiv:2207.07606 (2023)](https://arxiv.org/abs/2207.07606)
> - [Phys. Rev. B 109, 115428 (2024)](https://journals.aps.org/prb/abstract/10.1103/PhysRevB.109.115428) | [arXiv:2312.11613 (2024)](https://arxiv.org/abs/2312.11613)
> - [Phys. Rev. B 110, 115417 (2024)](https://journals.aps.org/prb/abstract/10.1103/PhysRevB.110.115417) | [arXiv:2407.06330 (2024)](https://arxiv.org/abs/2407.06330)


## What This Calculates

We compute **LDOS(ω, B)** — the local density of electronic states as a function of energy (ω) and magnetic field (B) — at the edge of a semi-infinite superconductor-semiconductor hybrid nanowire. This reveals:

- **Induced superconducting gap** from the proximity effect:
    - **Little-Parks oscillations** of the gap with magnetic flux:
- **Field-dependent subgap structure**:
    - **Caroli-de Gennes-Matricon bound states** (vortex-induced subgap states)
    - **Majorana zero modes** within topological regions

The system: An InAs semiconductor nanowire with a thin Al superconducting shell, subject to a perpendicular magnetic field.


## Quick Start

### Prerequisites

- **Julia 1.11+** — Download from [julialang.org](https://julialang.org/downloads/)
- **Git** (for cloning)

### Installation

```bash
git clone https://github.com/CarlosP24/Tutorial_QuanticaHybrids.git
cd Tutorial_QuanticaHybrids
julia --project=. -e 'using Pkg; Pkg.instantiate()'
```

*First-time setup takes several minutes for package compilation.*

---

## Two Ways to Use This Repository

### 🎓 Option 1: Interactive Tutorial (Recommended for Learning)

**Best for**: Understanding the physics and code step-by-step

Open `tutorial_notebook.ipynb` in VS Code with the Julia extension.

**Features**:
- ✅ Step-by-step walkthrough with detailed explanations
- ✅ All functions defined inline (no hidden code!)
- ✅ Reduced parameters for quick execution (~1-2 minutes)
- ✅ Interactive: modify parameters and see results immediately

**System Requirements**:
- Single core (no parallelization needed)
- 4GB RAM
- Runtime: ~1-2 minutes

---

### 🚀 Option 2: Production Calculation

**Best for**: Example of publication-quality calculation and figure generation.

Run the full calculation:
```bash
julia --project=. main.jl
```

**Features**:
- ✅ High-resolution parameter sweep (300×300 grid points)
- ✅ Full angular momentum sectors (Z = -5 to +5)
- ✅ Parallel execution (8 workers by default)
- ✅ Automatic data saving and figure generation

**System Requirements**:
- 8+ CPU cores (adjust `addprocs(8)` in main.jl)
- 8GB+ RAM
- Runtime: ~1-2 minutes (depending on system)

**Outputs**:
- `outputs/data/ldos.jld2` — Raw LDOS data
- `outputs/figures/ldos_heatmap.pdf` — Publication-quality figure

---

## Repository Structure

```
├── tutorial_notebook.ipynb      # 📓 Interactive tutorial (START HERE!)
├── main.jl                      # 🚀 Production calculation script
├── src/
│   ├── ldos_calculation.jl      # 🧮 Core calculation module
│   └── helpers.jl               # 🛠️ Utility functions (unit conversions)
├── docs/
│   └── cluster_workflow.md      # 🖥️ HPC deployment guide
├── outputs/                     # 📊 Generated results
│   ├── data/                    # Data files (JLD2 format)
│   └── figures/                 # Plots (PDF)
├── Project.toml                 # 📦 Julia dependencies
├── Manifest.toml                # 🔒 Exact package versions
└── LICENSE                      # ⚖️ GPL-3.0
```

---

## The Physics

### System Description

- **Semiconductor**: InAs nanowire (radius R = 70 nm, effective mass m* = 0.023 m₀)
- **Superconductor**: Thin Al shell (thickness d = 8 nm, gap Δ = 0.2 meV)
- **Spin-orbit coupling**: Rashba SOC with α = 20 meV·nm
- **Zeeman effect**: g-factor g = 15
- **Magnetic field**: Applied perpendicular to the wire axis (0-1 Tesla)

### Model

The calculation uses a **1D tight-binding model** (lattice constant a₀ = 5 nm) to describe the cylindrical nanowire:

1. **Semiconductor Hamiltonian** H_SM(B, Z):
   - Kinetic energy with magnetic field corrections
   - Rashba spin-orbit coupling
   - Zeeman splitting from parallel field component
   - Angular momentum quantum number Z (wraps around cylinder)

2. **Superconducting Proximity Effect** Σ(ω, B):
   - Computed via FullShell.jl (solves Usadel equation)
   - Includes Abrikosov-Gor'kov pair-breaking
   - Little-Parks oscillations from flux quantization
   - Vorticity n = round(Φ/Φ₀) counts flux quanta

3. **Green's Function** G(E, B, Z):
   - Semi-infinite geometry (surface at x = 0)
   - Schur decomposition for efficient surface G
   - Retarded Green's function G^R(E + iε)

4. **LDOS Extraction**:
   - LDOS(E) = -(1/π) Im[Tr(G(E))]
   - Summed over angular momentum sectors Z
   - Averaged over perimeter sites at edge

---

## Code Overview

### Core Functions (in `src/ldos_calculation.jl`)

| Function | Purpose |
|----------|---------|
| `NanowireParams` | Parameter struct with all physical constants |
| `build_nanowire_hamiltonian(p)` | Constructs tight-binding H_SM(B, Z) |
| `superconducting_selfenergy(p)` | Computes proximity effect Σ(ω, B) via FullShell.jl |
| `wire_greens(hSM, Σ!)` | Green's function for semi-infinite wire (Schur method) |
| `wire_ldos_at_edge(p)` | Extracts LDOS at wire edge |

### Main Calculation Steps (in `main.jl`)

1. **Setup**: Load packages and initialize parallel workers
2. **Parameter sweep**: Evaluate LDOS(E, B, Z) in parallel over grid
3. **Data processing**: Organize by angular momentum sectors
4. **Visualization**: Create heatmap showing gap, bound states, field evolution
5. **Save**: Export data (JLD2) and figure (PDF)

## Dependencies

Key packages (automatically installed):

- **[Quantica.jl](https://github.com/pablosanjose/Quantica.jl)**: Quantum lattice models and Green's functions
- **[FullShell.jl](https://github.com/CarlosP24/FullShell.jl)**: Here it is used for superconducting proximity effect calculations, but it contains a full toolkit for full-shell hybrid nanowires.
- **[Parameters.jl](https://github.com/mauro3/Parameters.jl)**: Parameter struct management.
- **[CairoMakie.jl](https://github.com/MakieOrg/Makie.jl)**: High-quality plotting
- **[JLD2.jl](https://github.com/JuliaIO/JLD2.jl)**: Data serialization
- **Distributed.jl**: Parallel computing (standard library)

Full dependency list in `Project.toml`.


## About

**Author**: Carlos Payá  
**Affiliation**: Instituto de Ciencia de Materiales de Madrid (ICMM), CSIC, Spain  
**Workshop**: International Workshop on Superconductor-Semiconductor Hybrids  
**Location**: Villard-de-Lans (Grenoble), France  
**Date**: February 2026  

**Questions or issues?** Open an issue on GitHub or contact through the repository.


## License

This project is licensed under the GNU General Public License v3.0 — see [LICENSE](LICENSE) for details.


*This repository is a pedagogical demonstration of the computational methods from our research. For the complete analysis including experimental data fitting and parameter extraction, see [FullShell.jl](https://github.com/CarlosP24/FullShell.jl) and code repositories of each publication.*
