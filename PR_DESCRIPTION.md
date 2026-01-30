# Pull Request: Add Hybrid Nanowire LDOS Example to Quantica.jl

## Summary

This PR adds a comprehensive example to the Quantica.jl documentation demonstrating LDOS calculations for superconductor-semiconductor hybrid nanowires. The example showcases several advanced Quantica.jl features that are not currently demonstrated in the documentation.

## What This Example Adds

### New Features Demonstrated

This example is the first in the documentation to demonstrate:

1. **Semi-infinite Green's functions** using Schur decomposition (`GS.Schur(boundary = 0)`)
2. **Self-energy modifiers** with `@onsite!` for proximity effects
3. **Complex parametric dependencies** including energy-dependent self-energies
4. **Multi-parameter sweeps** (energy, magnetic field, angular momentum)
5. **Practical multi-orbital systems** in Nambu (particle-hole) space

### Physical System

The example calculates the Local Density of States at the edge of an InAs/Al hybrid nanowire, revealing:
- Proximity-induced superconducting gap
- Little-Parks oscillations with magnetic flux
- Caroli-de Gennes-Matricon vortex bound states
- Topological Majorana zero modes (in certain parameter regimes)

This calculation type was used for theory figures in [Phys. Rev. Lett. 134, 206302 (2025)](https://link.aps.org/doi/10.1103/PhysRevLett.134.206302).

## Files Structure

The example consists of:

### Core Example Files
- **`quantica_example.jl`**: Self-contained runnable example (~300 lines, heavily documented)
- **`QUANTICA_EXAMPLE.md`**: Detailed tutorial-style documentation

### Supporting Repository
- Complete working repository at: https://github.com/CarlosP24/Tutorial_QuanticaHybrids
- Includes interactive notebook version for teaching
- Full production calculation scripts with parallel computing

## Proposed Documentation Changes

### To `docs/src/examples.md`

Replace the current empty file with:

```markdown
# Examples

This section provides complete worked examples demonstrating Quantica.jl's capabilities on realistic physical systems.

## Hybrid Nanowire LDOS Calculation

**Local Density of States in Superconductor-Semiconductor Nanowires**

Calculate the LDOS at the edge of a semi-infinite InAs/Al hybrid nanowire under perpendicular magnetic field, revealing proximity-induced superconducting gaps, Little-Parks oscillations, and vortex bound states.

**Quantica.jl features demonstrated:**
- Semi-infinite Green's functions (Schur decomposition)
- Self-energy modifiers for proximity effects
- Parametric Hamiltonians with complex field dependence
- Observable calculations from Green functions
- Multi-orbital systems with spin-orbit coupling

**Code:** [github.com/CarlosP24/Tutorial_QuanticaHybrids](https://github.com/CarlosP24/Tutorial_QuanticaHybrids)

**Documentation:** [Detailed tutorial](https://github.com/CarlosP24/Tutorial_QuanticaHybrids/blob/main/QUANTICA_EXAMPLE.md)

**Physics reference:** [Phys. Rev. Lett. 134, 206302 (2025)](https://link.aps.org/doi/10.1103/PhysRevLett.134.206302)

### Quick Start

```julia
# Clone and run
using Pkg
Pkg.activate(temp=true)
Pkg.add(["Quantica", "CairoMakie"])

# Download example
download("https://raw.githubusercontent.com/CarlosP24/Tutorial_QuanticaHybrids/main/quantica_example.jl", "example.jl")

# Run
include("example.jl")
```

---

*More examples will be added over time. If you have developed an interesting application of Quantica.jl and would like to contribute an example, please open a pull request!*
```

## Code Quality and Documentation

### Code Features
- ✅ **Self-contained**: Runs with only Quantica.jl and CairoMakie
- ✅ **Heavily documented**: ~40% comments explaining physics and Quantica features
- ✅ **Well-structured**: Clear separation into logical sections
- ✅ **Educational**: Explains both physics and Quantica.jl usage
- ✅ **Tested**: Runs successfully with Quantica.jl v0.25
- ✅ **Fast**: ~30 seconds execution for 50×50 grid

### Documentation Features
- ✅ **Comprehensive tutorial**: Step-by-step walkthrough
- ✅ **Physics background**: Explains what is being calculated and why
- ✅ **Code explanations**: Every major function is explained
- ✅ **Multiple entry points**: Quick example and full repository
- ✅ **References**: Links to relevant publications

## Why This Example is Valuable

1. **Fills documentation gap**: Currently, `docs/src/examples.md` is empty
2. **Advanced features**: Demonstrates capabilities not shown in tutorials (Schur solver, self-energies)
3. **Real research application**: Based on published work, shows Quantica.jl in action
4. **Teaching resource**: Being used for international workshop in Feb 2026
5. **Community contribution**: First external example contribution

## Testing

The example has been tested with:
- Julia 1.9, 1.10, 1.11
- Quantica.jl v0.25
- CairoMakie.jl v0.12

**Execution time**: ~30 seconds for default parameters (50×50 grid, 5 angular momentum sectors)

## Repository Quality

The full repository (https://github.com/CarlosP24/Tutorial_QuanticaHybrids) includes:
- MIT License
- Comprehensive README
- Project.toml with proper dependencies
- Multiple usage modes (example, tutorial, production)
- Documentation for cluster computing (optional)

## Maintenance Commitment

I (Carlos Payá) commit to:
- Maintaining compatibility with Quantica.jl updates
- Responding to issues related to this example
- Updating documentation if Quantica.jl APIs change
- Adding more examples if useful

## Suggested Review Points

1. **Code quality**: Is the code idiomatic and well-documented?
2. **Documentation**: Is the tutorial clear and comprehensive?
3. **Integration**: Does it fit well with existing documentation structure?
4. **Scope**: Is the level of complexity appropriate for the examples section?
5. **Dependencies**: Are external dependencies (FullShell.jl) handled appropriately?

## Alternative Approaches Considered

### Option 1: Include full code in documentation
❌ Too long (~300 lines) for inline documentation

### Option 2: Create minimal example with link
❌ Doesn't showcase full capabilities

### Option 3: Current approach (selected)
✅ Full example in external repo + comprehensive tutorial + minimal integration in docs
✅ Provides complete working example while keeping docs clean
✅ Allows for multiple usage modes (quick example, full tutorial, production)

## Questions for Maintainers

1. **External dependencies**: The full tutorial uses FullShell.jl. Should I create a version that doesn't depend on it, or is the current approach (FullShell.jl only for advanced features) acceptable?

2. **Documentation location**: Should this be in `docs/src/examples.md` as a list, or should each example have its own page?

3. **Code location**: Should the example code be:
   - In the main Quantica.jl repo under `examples/`?
   - In external repo (current approach)?
   - Both?

4. **Versioning**: How should compatibility with Quantica.jl versions be indicated?

## Checklist

- [x] Code runs successfully
- [x] Documentation is complete and clear
- [x] Example is self-contained
- [x] Repository has proper license
- [x] README is comprehensive
- [x] Links to relevant publications included
- [x] Tested with latest Quantica.jl release

## Contact

**Author**: Carlos Payá  
**Email**: carlos.paya@csic.es  
**GitHub**: @CarlosP24  
**Affiliation**: CSIC (Spanish National Research Council)

---

Thank you for considering this contribution! I'm happy to make any changes or improvements based on your feedback.
