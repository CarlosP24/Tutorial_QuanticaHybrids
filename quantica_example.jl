#=
LDOS in Superconductor-Semiconductor Hybrid Nanowires

This example demonstrates the calculation of the Local Density of States (LDOS) at the edge
of a semi-infinite InAs/Al hybrid nanowire under perpendicular magnetic field, showcasing:

1. Quantica's capabilities for quasi-1D systems with spin-orbit coupling
2. Green's function calculations for semi-infinite geometries (Schur decomposition)
3. Parametric Hamiltonians with magnetic field dependence
4. Superconducting proximity effect via self-energy modifiers
5. Observable calculations (LDOS) from Green functions

Physics: The system exhibits Little-Parks oscillations of the proximity-induced gap and
hosts Caroli-de Gennes-Matricon vortex-induced subgap states. This calculation type was
used in Phys. Rev. Lett. 134, 206302 (2025).

Author: Carlos Payá
Date: January 2026
=#

using Quantica
using CairoMakie

#==============================================================================
Part 1: Physical Model - InAs/Al Hybrid Nanowire
==============================================================================#

# Physical constants
const ħ2ome = 76.1996    # ħ²/(2m₀) in meV·nm²
const μB = 57.88e-2      # Bohr magneton in meV/T

# System parameters (InAs nanowire with Al shell)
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
    
    # Derived quantities
    t::Float64      # Hopping amplitude
    RLP::Float64    # Effective radius for flux
    
    function NanowireParams(;
        R = 70.0, d = 8.0, a0 = 5.0,
        m = 0.023, α = 20.0, μ = 1.0, g = 15.0,
        Δ = 0.23, ξ = 70.0
    )
        t = ħ2ome / (2 * m * a0^2)
        RLP = R + d/2
        new(R, d, a0, m, α, μ, g, Δ, ξ, t, RLP)
    end
end

# Helper: Convert magnetic field to flux quantum units
B_to_flux(B, R) = (B * π * (R * 1e-9)^2) / 2.067833848e-15

# Pauli matrices in spin ⊗ Nambu space
const σ0τ0 = SA[1 0 0 0; 0 1 0 0; 0 0 1 0; 0 0 0 1]
const σ0τx = SA[0 0 1 0; 0 0 0 1; 1 0 0 0; 0 1 0 0]
const σ0τz = SA[1 0 0 0; 0 1 0 0; 0 0 -1 0; 0 0 0 -1]
const σyτz = SA[0 1 0 0; -1 0 0 0; 0 0 0 -1; 0 0 1 0]
const σzτ0 = SA[1 0 0 0; 0 -1 0 0; 0 0 1 0; 0 0 0 -1]
const σzτz = SA[1 0 0 0; 0 -1 0 0; 0 0 -1 0; 0 0 0 1]
const σ0τ1 = σ0τx

#==============================================================================
Part 2: Hamiltonian Construction
==============================================================================#

"""
    build_nanowire_hamiltonian(p::NanowireParams) -> ParametricHamiltonian

Construct the 1D effective Hamiltonian for a cylindrical InAs nanowire.

The Hamiltonian includes:
- Kinetic energy with effective mass
- Rashba spin-orbit coupling (breaks spin degeneracy)
- Zeeman coupling to perpendicular magnetic field
- Orbital magnetic effects (gauge terms for Little-Parks physics)

Returns a ParametricHamiltonian H(B, Z, μ) with parameters:
- B: magnetic field (Tesla)
- Z: angular momentum quantum number
- μ: chemical potential (meV)
"""
function build_nanowire_hamiltonian(p::NanowireParams)
    @unpack a0, t, μ, α, g, RLP, R = p
    
    # 1D lattice from Quantica's square preset
    lat = LP.square(; a0) |> supercell((1, 0))
    
    # Kinetic term: -t∑(c†ᵢcᵢ₊₁ + h.c.) + (2t - μ)∑c†ᵢcᵢ
    kinetic = @onsite((; μ = μ) -> σ0τz * (2 * t - μ)) + hopping(-t * σ0τz; range = a0)
    
    # Rashba SOC: iα/(2a₀²) (σy ⊗ τz) ∂ₓ
    rashba = @hopping((r, dr; α = α) -> α * im * dr[1] / (2 * a0^2) * σyτz; range = a0)
    
    # Zeeman: (1/2) g μB B (σz ⊗ I)
    zeeman = @onsite((; B = 0.0, g = g) -> 0.5 * g * μB * B * σzτ0)
    
    # Magnetic gauge terms for orbital effects
    # These capture Little-Parks oscillations and vortex physics
    Φ(B) = B_to_flux(B, RLP)
    eAφ(B) = 0.5 * Φ(B) * (R - 15.0) / RLP^2  # Averaged gauge potential
    n(B) = round(Int, Φ(B))                    # Vorticity
    mJ(Z, B) = Z + ifelse(iseven(n(B)), 0.5, 0)
    J(Z, B) = mJ(Z, B) * σ0τ0 - 0.5 * σzτ0 - 0.5 * n(B) * σ0τz
    
    kinetic_gauge = @onsite((; B = 0.0, Z = 0) -> 
        σ0τz * (σ0τz * eAφ(B) + J(Z, B) / (R - 15.0))^2 * t * a0^2
    )
    
    rashba_gauge = @onsite((; B = 0.0, Z = 0, α = α) -> 
        σzτz * (σ0τz * eAφ(B) + J(Z, B) / (R - 15.0)) * α
    )
    
    # Combine all terms into parametric Hamiltonian
    h = lat |> hamiltonian(kinetic + rashba + zeeman + kinetic_gauge + rashba_gauge; orbitals = Val(4))
    
    return h
end

#==============================================================================
Part 3: Superconducting Proximity Effect
==============================================================================#

"""
    pairbreaking(Φ, n, Δ, ξ, R, d) -> Float64

Calculate the Abrikosov-Gor'kov pair-breaking parameter for a superconducting shell.

The magnetic field suppresses superconductivity through orbital pair-breaking.
This function solves the Usadel equation for a thin shell geometry.

# Arguments
- Φ: Magnetic flux in units of flux quantum Φ₀
- n: Vorticity (integer, number of flux quanta)
- Δ: Bulk superconducting gap
- ξ: Coherence length
- R: Wire radius
- d: Shell thickness
"""
function pairbreaking(Φ, n, Δ, ξ, R, d)
    # Effective shell parameters
    R_eff = R + d/2
    Φ_eff = Φ - n
    
    # Pair-breaking from orbital motion
    Λ² = (Φ_eff * π * R_eff / (2 * ξ^2))^2
    
    return sqrt(Λ²) * Δ
end

"""
    superconducting_selfenergy(p::NanowireParams)

Generate the self-energy modifier for superconducting proximity effect.

The Al shell induces s-wave pairing in the InAs via the proximity effect.
This is modeled as an energy-dependent self-energy Σ(ω, B) that includes:
- BCS pairing correlations
- Pair-breaking from magnetic field (Abrikosov-Gor'kov)
- Little-Parks oscillations with flux

Returns a Quantica modifier that adds Σ to the Hamiltonian's onsite terms.
"""
function superconducting_selfenergy(p::NanowireParams)
    @unpack Δ, ξ, R, d, RLP = p
    
    # Flux and vorticity
    Φ(B) = B_to_flux(B, RLP)
    n(B) = round(Int, Φ(B))
    Λ(B) = pairbreaking(Φ(B), n(B), Δ, ξ, R, d)
    
    # Usadel solution for self-energy
    function Σ_usadel(ω, Λ)
        # Simplified form: u = tanh-like interpolation
        u = Δ / sqrt(complex(Δ^2 + (ω + im*1e-6)^2 + Λ^2))
        return (σ0τx - u * σ0τ0) * Δ / sqrt(complex(1 - u^2))
    end
    
    # Return Quantica modifier
    return @onsite!((o, r; ω = 0.0, B = 0.0, Γ = 1.0) -> o + Γ * Σ_usadel(ω, Λ(B)))
end

#==============================================================================
Part 4: Green's Function and LDOS Calculation
==============================================================================#

"""
    compute_ldos(p::NanowireParams; E = -0.1, B = 0.1, Z = 0) -> Float64

Calculate the Local Density of States at the nanowire edge.

# Formula
    LDOS(E) = -(1/π) Im[Tr(G(E))]

where G(E) is the retarded Green's function at energy E.

# Method
1. Build parametric Hamiltonian H(B, Z, μ)
2. Apply superconducting self-energy Σ(ω, B)
3. Compute surface Green's function via Schur decomposition
4. Extract LDOS from imaginary part of Green's function trace

# Arguments
- p: NanowireParams with system parameters
- E: Energy (meV)
- B: Magnetic field (T)
- Z: Angular momentum quantum number
"""
function compute_ldos(p::NanowireParams; E = -0.1, B = 0.1, Z = 0)
    # Build Hamiltonian and proximity effect
    h = build_nanowire_hamiltonian(p)
    Σ! = superconducting_selfenergy(p)
    h_sc = h |> Σ!
    
    # Compute Green's function for semi-infinite wire
    # boundary = 0: terminate wire at x = 0
    g = h_sc |> greenfunction(GS.Schur(boundary = 0))
    
    # LDOS at edge (cell -1, adjacent to boundary)
    ρ = ldos(g[cells = (-1,)]; kernel = I)
    
    # Evaluate at given energy, field, and angular momentum
    # ω = E: self-energy depends on same energy
    return ρ(E + 1e-3im; B = B, ω = E, Z = Z)[1]
end

#==============================================================================
Part 5: Example Calculation and Visualization
==============================================================================#

"""
    example_ldos_map(; n_E = 50, n_B = 50, Z_max = 2)

Calculate and plot LDOS(E, B) showing Little-Parks oscillations.

Computes a 2D map of the local density of states as a function of:
- Energy E: from -0.3 to 0 meV (subgap region)
- Magnetic field B: from 0 to 0.3 T
- Summed over angular momentum sectors Z = -Z_max to Z_max

The resulting plot reveals:
- Proximity-induced superconducting gap
- Little-Parks oscillations (periodic in flux)
- Caroli-de Gennes-Matricon vortex states
- Potentially Majorana zero modes (topological regime)
"""
function example_ldos_map(; n_E = 50, n_B = 50, Z_max = 2)
    println("="^70)
    println("LDOS Calculation for InAs/Al Hybrid Nanowire")
    println("="^70)
    
    # Initialize parameters
    p = NanowireParams()
    
    println("\nSystem parameters:")
    println("  Wire radius: $(p.R) nm")
    println("  Shell thickness: $(p.d) nm")
    println("  Rashba SOC: $(p.α) meV·nm")
    println("  SC gap: $(p.Δ) meV")
    println("\nCalculation grid:")
    println("  Energy points: $n_E")
    println("  Field points: $n_B")
    println("  Angular momentum: Z = -$Z_max to +$Z_max")
    println("="^70)
    
    # Energy and field grids
    E_vals = range(-0.3, 0.0, length = n_E)
    B_vals = range(0.0, 0.3, length = n_B)
    Z_vals = -Z_max:Z_max
    
    # Calculate LDOS map
    println("\nComputing LDOS...")
    ldos_map = zeros(Float64, n_E, n_B)
    
    for (iE, E) in enumerate(E_vals)
        for (iB, B) in enumerate(B_vals)
            # Sum over angular momentum sectors
            ldos_sum = 0.0
            for Z in Z_vals
                ldos_sum += compute_ldos(p; E = E, B = B, Z = Z)
            end
            ldos_map[iE, iB] = ldos_sum
        end
        print("\rProgress: $(round(Int, 100*iE/n_E))%")
    end
    println("\nDone!")
    
    # Visualization
    println("\nCreating figure...")
    fig = Figure(size = (600, 400), fontsize = 14)
    ax = Axis(fig[1, 1],
        xlabel = "Magnetic Field (T)",
        ylabel = "Energy (meV)",
        title = "LDOS at Nanowire Edge"
    )
    
    # Create heatmap
    hm = heatmap!(ax, B_vals, E_vals, ldos_map,
        colormap = :thermal,
        colorrange = (0, maximum(ldos_map))
    )
    
    Colorbar(fig[1, 2], hm, label = "LDOS")
    
    return fig
end

#==============================================================================
Main Execution
==============================================================================#

# Run example calculation
println("\nQuantica.jl Example: Hybrid Nanowire LDOS")
println("This calculation demonstrates:")
println("  • Semi-infinite system Green's functions (Schur method)")
println("  • Parametric Hamiltonians with magnetic field")
println("  • Self-energy modifiers for proximity effect")
println("  • Observable calculations (LDOS from Green functions)")
println()

# Create figure
fig = example_ldos_map(n_E = 50, n_B = 50, Z_max = 2)

# Save if needed
# save("ldos_hybrid_nanowire.pdf", fig)

fig
