using Quantica
using FullShell
using Parameters
using ProgressMeter     # Progress bars

include("helpers.jl")


#==============================================================================
PART 1: System Parameters
==============================================================================#

"""
Physical and numerical parameters for the InAs/Al nanowire calculation.
All values in meV and nm units unless specified.
"""
@with_kw struct NanowireParams
    # Constants
    ħ2ome = 76.1996             #ħ²/2m₀ in meV·nm²
    μB = 57.88e-2                  #Bohr magneton in meV/T

    # Geometry
    R::Float64 = 70.0           # Wire radius
    d::Float64 = 8.0            # Shell thickness
    w::Float64 = 30.0           # Width of the potential well close to the interface
    a0::Float64 = 5.0           # Lattice constant

    # InAs semiconductor parameters  
    m::Float64 = 0.023          # Effective mass (m₀ units)
    α::Float64 = 20             # Rashba SOC
    μ::Float64 = 1            # Chemical potential
    g::Float64 = 15.0          # Landé g-factor
    
    # Aluminum shell parameters
    Δ::Float64 = 0.23           # Bulk gap
    ξ::Float64 = 70.0           # Coherence length
    
    # Magnetic field range
    B_min::Float64 = 0.0        # Minimum field (T)
    B_max::Float64 = 0.3        # Maximum field (T)
    n_B::Int = 300              # Number of B points
    
    # Energy range
    E_min::Float64 = -0.25      # Minimum energy
    E_max::Float64 = 0.         # Maximum energy. Self-energy is only valid for negative energies.
    n_E::Int = 301              # Number of E points

    # Angular momentum sectors to include
    Z_max::Int = 5              # Max |Z| value

    # Derived parameters
    t::Float64 = ħ2ome / (2 * m * a0^2)  # Hopping parameter 
    Rav = R - w/2
    RLP = R + d/2
end

# # Create parameter instance
# params = NanowireParams()

# println("System parameters:")
# println("  Wire radius: $(params.R) nm")
# println("  Shell thickness: $(params.d) nm")
# println("  Potential well width: $(params.w) nm")
# println("  Rashba SOC: $(params.α) meV·nm")
# println("  Chemical potential: $(params.μ) meV")
# println("  g-factor: $(params.g)")
# println("  SC gap: $(params.Δ) meV")
# println("  SC coherence length: $(params.ξ) nm")

#==============================================================================
PART 2: Hamiltonian Construction
==============================================================================#

"""
Build the tight-binding Hamiltonian for the InAs nanowire.

This function constructs the effective 1D Hamiltonian that captures the physics
of a cylindrical nanowire using angular momentum quantum numbers.

# Physics included:
- Kinetic energy: nearest-neighbor hopping with effective mass m*
- Rashba spin-orbit coupling: breaks spin degeneracy
- Zeeman coupling: spin coupling to magnetic field (proportional to g-factor)
- Magnetic gauge: orbital effects of perpendicular field (Little-Parks physics)

# Returns:
- hSM: Parametric Hamiltonian H(B, Z, μ) where:
  * B: magnetic field (Tesla)
  * Z: angular momentum quantum number
  * μ: chemical potential (meV)
"""
function build_nanowire_hamiltonian(p::NanowireParams)
    @unpack a0, t, μ, α, g, μB, Rav, RLP = p

    # Lattice: 1D lattice from Quantica square preset
    lat = LP.square(; a0) |> supercell((1, 0))

    # Kinetic term (hopping + chemical potential)
    kinetic = @onsite((; μ = μ) ->
        σ0τz * (2 * t - μ)
    ) + hopping(
        -t * σ0τz;
        range = a0
    )

    # Rashba spin-orbit coupling
    rashba = @hopping((r, dr; α = α) ->
        α * im * dr[1] / (2 * a0^2) * σyτz;
        range = a0
    )

    # Zeeman coupling to magnetic field
    zeeman = @onsite((; B = 0, g = g) ->
        0.5 * g * μB * B * σzτ0
    )

    # Magnetic field gauge terms
    Φ(B) = B_to_flux(B, RLP)
    eAφ(B) = 0.5 * Φ(B) * Rav / RLP^2
    n(B) = round(Int, Φ(B))
    mJ(Z, B) = Z + ifelse(iseven(n(B)), 0.5, 0)
    J(Z, B) = mJ(Z, B) * σ0τ0 - 0.5 * σzτ0 - 0.5 * n(B) * σ0τz
    
    kinetic_gauge = @onsite((; B = 0, Z = 0) ->
        σ0τz * (σ0τz * eAφ(B) + J(Z, B) / Rav)^2 * t * a0^2
    )
    
    rashba_gauge = @onsite((; B = 0, Z = 0, α = α) ->
        σzτz * (σ0τz * eAφ(B) + J(Z, B) / Rav) * α 
    )

    # Combine all terms
    hSM = lat |> hamiltonian(kinetic + rashba + zeeman + kinetic_gauge + rashba_gauge; orbitals = Val(4))

    return hSM
end

"""
    superconducting_selfenergy(p::NanowireParams)

Compute the self-energy from the superconducting Al shell.

The superconducting shell induces pairing correlations in the semiconductor
through the proximity effect. This is captured by a self-energy Σ(ω, B) that
depends on energy and magnetic field.

# Physics:
- Usadel equation: describes diffusive superconductivity in the shell
- Pair-breaking: Abrikosov-Gor'kov suppression of pairing by magnetic field
- Little-Parks: oscillation of gap with flux due to vortex formation
- Vorticity: integer n counts how many flux quanta thread the shell

# Returns:
- Σ!: Quantica modifier that adds self-energy to Hamiltonian onsite terms
  Call as: hSC = hSM |> Σ! to get superconducting Hamiltonian
"""
function superconducting_selfenergy(p::NanowireParams)
    @unpack Δ, ξ, R, d, RLP = p

    # Flux and vorticity
    Φ(B) = B_to_flux(B, RLP)
    n(B) = round(Int, Φ(B))

    # Pair-breaking parameter (Abrikosov-Gor'kov)
    Λ(B) = pairbreaking(Φ(B), n(B), Δ, ξ, R, d)

    # Self-energy formula (Usadel equation solution)
    Σ(ω, Λ) = begin
        u = FullShell.uUsadel(Δ, Λ, ω)
        (σ0τx - u * σ0τ0) / sqrt(complex(1 - u^2))
    end

    # Quantica modifier to apply self-energy to onsite terms
    Σ! = @onsite!((o, r; ω = 0, B = 0, Γ = Δ) ->
        o + Γ * Σ(ω, Λ(B))
    )

    return Σ!
end

"""
    wire_greens(hSM, Σ!)

The Green's function G(E) contains complete information about the system's
response to a perturbation at energy E. For a semi-infinite system, we're
specifically interested in the *surface* Green's function at the termination.

# Method:
- Schur decomposition: efficient algorithm for semi-infinite systems
- Returns surface G at boundary (where physical measurements occur)
- Parametric: g(E; B, ω, Z) depends on field, energy, angular momentum

# Inputs:
- hSM: Semiconductor Hamiltonian (without superconductivity)
- Σ!: Self-energy modifier (adds proximity effect)

# Returns:
- g: Green's function object (callable function)
  Usage: g_matrix = g(E; B = 0.1, ω = E, Z = 0)
"""
function wire_greens(hSM, Σ!)
    # Apply superconducting self-energy to Hamiltonian
    hSC = hSM |> Σ!
    
    # Compute Green's function for semi-infinite wire (Schur method)
    # boundary = 0 means we terminate at position 0
    g = hSC |> greenfunction(GS.Schur(boundary = 0)) 

    return g
end

"""
    wire_ldos_at_edge(p::NanowireParams)

LDOS(E) measures the density of available electronic states at energy E
and spatial position r. We compute it at the wire edge (x = 0) where
experimental measurements (tunneling spectroscopy) occur.

# Formula:
    LDOS(E) = -(1/π) Im[Tr(G(E))]

where the trace is over all orbital degrees of freedom, averaged over sites
at the wire perimeter (the edge cell).

# Implementation:
- cells = (-1,): select edge cell (cell -1 is next to boundary at 0)
- kernel = I: sum over all orbitals (spin, particle-hole)
- Result: total LDOS per site (not per orbital)

# Inputs:
- p: NanowireParams with all physical parameters

# Returns:
- ρ: LDOS function object
  Usage: ρ(E; B = 0.1, ω = E, Z = 0) returns LDOS value at energy E
"""
function wire_ldos_at_edge(p::NanowireParams)
    # Build Hamiltonian and self-energy
    hSM = build_nanowire_hamiltonian(p)
    Σ! = superconducting_selfenergy(p)
    g = wire_greens(hSM, Σ!)
    
    # Compute LDOS only at edge cell (cell -1, next to boundary at 0)
    # kernel = I sums over all orbitals to get total LDOS per site
    ρ = ldos(g[cells = (-1,)]; kernel = I)
    
    return ρ
end
