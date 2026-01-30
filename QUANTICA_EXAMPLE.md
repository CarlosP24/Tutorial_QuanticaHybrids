# Hybrid Nanowire LDOS Calculation

This example demonstrates the calculation of the Local Density of States (LDOS) at the edge of a semi-infinite InAs/Al superconductor-semiconductor hybrid nanowire under perpendicular magnetic field. The system exhibits rich physics including Little-Parks oscillations, Caroli-de Gennes-Matricon vortex bound states, and potentially topological Majorana zero modes.

**Key Quantica.jl features demonstrated:**
- Parametric Hamiltonians with complex parameter dependence
- Green's functions for semi-infinite geometries using Schur decomposition
- Self-energy modifiers for superconducting proximity effects
- Observable calculations (LDOS) from Green functions
- Multi-orbital systems with spin-orbit coupling

**Physics background:** This calculation type was used for theory figures in [Phys. Rev. Lett. 134, 206302 (2025)](https://link.aps.org/doi/10.1103/PhysRevLett.134.206302). A complete package for modeling full-shell nanowires is available in [FullShell.jl](https://github.com/CarlosP24/FullShell.jl).

## The Physical System

We consider a cylindrical InAs semiconductor nanowire with a thin Al superconducting shell, subject to a perpendicular magnetic field **B**. The system can be modeled as an effective 1D Hamiltonian by expanding in angular momentum eigenstates.

### What We Calculate: LDOS(ω, B)

The **Local Density of States** at energy ω and field B reveals:

- **Induced superconducting gap** from proximity to the Al shell
- **Little-Parks oscillations**: periodic modulation of the gap with magnetic flux Φ/Φ₀
- **Caroli-de Gennes-Matricon bound states**: vortex-induced subgap states
- **Majorana zero modes**: topologically protected states (in certain parameter regimes)

The LDOS is computed from the imaginary part of the Green's function:

```math
\text{LDOS}(\omega) = -\frac{1}{\pi} \text{Im}[\text{Tr}(G(\omega))]
```

For a semi-infinite system, we specifically calculate the **surface** Green's function at the wire termination, where experimental measurements (e.g., scanning tunneling spectroscopy) are performed.

## Code Structure

The example is organized in five parts:

1. **Physical Model**: System parameters and constants
2. **Hamiltonian Construction**: Build the parametric tight-binding Hamiltonian
3. **Proximity Effect**: Model the superconducting self-energy
4. **Green's Function**: Compute the Green's function and LDOS
5. **Visualization**: Create LDOS(E, B) maps

## Part 1: Physical Model

We define a parameter structure containing all system properties:

```julia
struct NanowireParams
    # Geometry (nm)
    R::Float64      # Wire radius
    d::Float64      # Shell thickness
    a0::Float64     # Lattice constant
    
    # InAs semiconductor
    m::Float64      # Effective mass (m₀ units)
    α::Float64      # Rashba SOC (meV·nm)
    μ::Float64      # Chemical potential (meV)
    g::Float64      # Landé g-factor
    
    # Al superconductor
    Δ::Float64      # Bulk gap (meV)
    ξ::Float64      # Coherence length (nm)
end
```

Default values correspond to realistic experimental parameters: R = 70 nm wire radius, d = 8 nm shell thickness, Rashba SOC α = 20 meV·nm, and Al gap Δ = 0.23 meV.

## Part 2: Building the Hamiltonian

The effective 1D Hamiltonian includes several physical ingredients:

### Kinetic Energy and Rashba SOC

```julia
# 1D lattice from Quantica's presets
lat = LP.square(; a0) |> supercell((1, 0))

# Kinetic term with nearest-neighbor hopping
kinetic = @onsite((; μ = μ) -> σ0τz * (2 * t - μ)) + 
          hopping(-t * σ0τz; range = a0)

# Rashba spin-orbit coupling
rashba = @hopping((r, dr; α = α) -> 
    α * im * dr[1] / (2 * a0^2) * σyτz; range = a0)
```

The Hamiltonian is written in the **Nambu spinor basis**: (↑, ↓, ↑̄, ↓̄) where particles (↑, ↓) and holes (↑̄, ↓̄) are combined. The notation uses Pauli matrices in spin ⊗ Nambu space:
- `σ0τz`: particle-hole space, diagonal in spin
- `σyτz`: spin rotation, particle-hole diagonal

### Magnetic Field Effects

The perpendicular magnetic field has two effects:

1. **Zeeman coupling** (splits spin states):
```julia
zeeman = @onsite((; B = 0.0, g = g) -> 0.5 * g * μB * B * σzτ0)
```

2. **Orbital effects** (gauge terms encoding flux):
```julia
# Magnetic flux in units of flux quantum
Φ(B) = B_to_flux(B, RLP)
n(B) = round(Int, Φ(B))  # Vorticity

# Gauge-dependent terms
kinetic_gauge = @onsite((; B = 0.0, Z = 0) -> 
    σ0τz * (σ0τz * eAφ(B) + J(Z, B) / R_avg)^2 * t * a0^2)
```

The vorticity `n(B)` counts flux quanta threading the shell and changes the physics qualitatively (even vs. odd vorticity).

## Part 3: Superconducting Proximity Effect

The Al shell induces s-wave pairing in the InAs via proximity effect. This is captured by an energy and field-dependent **self-energy** Σ(ω, B):

```julia
function superconducting_selfenergy(p::NanowireParams)
    # Pair-breaking from magnetic field (Abrikosov-Gor'kov)
    Φ(B) = B_to_flux(B, RLP)
    n(B) = round(Int, Φ(B))
    Λ(B) = pairbreaking(Φ(B), n(B), Δ, ξ, R, d)
    
    # Self-energy from Usadel equation
    function Σ_usadel(ω, Λ)
        u = Δ / sqrt(complex(Δ^2 + ω^2 + Λ^2))
        return (σ0τx - u * σ0τ0) * Δ / sqrt(complex(1 - u^2))
    end
    
    # Return as Quantica modifier
    return @onsite!((o, r; ω = 0.0, B = 0.0, Γ = 1.0) -> 
        o + Γ * Σ_usadel(ω, Λ(B)))
end
```

The `@onsite!` macro creates a **modifier** that adds the self-energy to existing onsite terms. This is applied via:

```julia
h_sc = h |> Σ!  # Add proximity effect to Hamiltonian
```

## Part 4: Green's Function and LDOS

### Computing the Green's Function

For a semi-infinite system (nanowire extending to x → ∞), Quantica's `Schur` solver efficiently computes the **surface** Green's function at the boundary:

```julia
g = h_sc |> greenfunction(GS.Schur(boundary = 0))
```

The `boundary = 0` argument specifies where the system terminates. This uses the Schur decomposition to project out bulk modes and retain only surface physics.

### Extracting the LDOS

The `ldos` function computes the local density of states from the Green's function:

```julia
# LDOS at edge cell (cell -1, adjacent to boundary)
ρ = ldos(g[cells = (-1,)]; kernel = I)

# Evaluate at specific energy, field, and angular momentum
ldos_value = ρ(E + 1e-3im; B = B, ω = E, Z = Z)[1]
```

Key points:
- `cells = (-1,)`: select the edge unit cell
- `kernel = I`: trace over all orbitals (sum spin and particle-hole)
- Small imaginary part `+1e-3im` ensures retarded Green's function
- Parameters `B`, `ω`, `Z` specify field, energy, and angular momentum

## Part 5: Creating LDOS Maps

The full power of the calculation is revealed by sweeping energy and field:

```julia
function example_ldos_map(; n_E = 50, n_B = 50, Z_max = 2)
    p = NanowireParams()
    
    # Grids
    E_vals = range(-0.3, 0.0, length = n_E)
    B_vals = range(0.0, 0.3, length = n_B)
    Z_vals = -Z_max:Z_max
    
    # Calculate LDOS
    ldos_map = zeros(Float64, n_E, n_B)
    for (iE, E) in enumerate(E_vals), (iB, B) in enumerate(B_vals)
        # Sum over angular momentum sectors
        for Z in Z_vals
            ldos_map[iE, iB] += compute_ldos(p; E = E, B = B, Z = Z)
        end
    end
    
    # Visualize
    heatmap(B_vals, E_vals, ldos_map, 
        colormap = :thermal,
        xlabel = "Magnetic Field (T)",
        ylabel = "Energy (meV)")
end
```

### Physical Features in the Plot

The resulting LDOS(E, B) map shows:

1. **Dark region near E = 0**: Proximity-induced superconducting gap
2. **Vertical bright bands**: Little-Parks oscillations (periodic in Φ/Φ₀)
3. **Bright spots in gap**: Caroli-de Gennes-Matricon vortex bound states
4. **Zero-energy crossing**: Potential topological transition

## Running the Example

The complete code is available in [`quantica_example.jl`](https://github.com/CarlosP24/Tutorial_QuanticaHybrids/blob/main/quantica_example.jl). To run:

```julia
# In Julia REPL
include("quantica_example.jl")

# Or from command line
julia quantica_example.jl
```

**Requirements:**
- Julia 1.9+
- Quantica.jl
- CairoMakie (for visualization)

For faster computation, reduce grid resolution:
```julia
fig = example_ldos_map(n_E = 30, n_B = 30, Z_max = 1)
```

## Extensions and Variations

This example can be extended in several ways:

1. **Full parameter sweep**: Vary Rashba SOC, chemical potential, or g-factor
2. **Conductance**: Replace `ldos` with `conductance` to compute transport
3. **Finite wire**: Remove `Schur` boundary for closed system spectrum
4. **Different geometries**: Adapt to planar junctions or other hybrid structures
5. **Josephson effect**: Add two superconducting contacts for Josephson current

For a complete package with more advanced features (angular momentum decomposition, Usadel solver, etc.), see [FullShell.jl](https://github.com/CarlosP24/FullShell.jl).

## References

- **Theory paper**: [Phys. Rev. Lett. 134, 206302 (2025)](https://link.aps.org/doi/10.1103/PhysRevLett.134.206302) - *Subgap states in full-shell hybrid nanowires*
- **Related works**:
  - [Phys. Rev. B 107, 155423 (2023)](https://journals.aps.org/prb/abstract/10.1103/PhysRevB.107.155423) - *Phase control of bound states*
  - [Phys. Rev. B 109, 115428 (2024)](https://journals.aps.org/prb/abstract/10.1103/PhysRevB.109.115428) - *Majorana states in full-shell nanowires*

---

**Author**: Carlos Payá  
**Date**: January 2026  
**Full repository**: [github.com/CarlosP24/Tutorial_QuanticaHybrids](https://github.com/CarlosP24/Tutorial_QuanticaHybrids)
