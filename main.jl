#=
LDOS Calculation for Full-Shell Hybrid Nanowires
================================================

This script demonstrates the calculation of Local Density of States (LDOS)
at the edge of a semi-infinite InAs/Al hybrid nanowire under magnetic field.

A calculation like this was used for the theory figures in Phys. Rev. Lett. 134, 206302 (2025).
A complete package for modelling full-shell nanowires is available in FullShell.jl.

Author: Carlos Payá
Date: February 2026
Workshop: International Workshop on Superconductor Semiconductor Hybrids, Villard-de-Lans, France
=#

# Project setup
using Pkg
Pkg.activate(@__DIR__)
Pkg.instantiate()

using Distributed       # For Parallel computing
using JLD2              # For saving/loading data
using CairoMakie        # For plotting

# Add workers and load module on them too
addprocs(8)             # Adjust number of processes as needed
@everywhere begin    
    include("src/ldos_calculation.jl")
end

# Also load on main process
include("src/ldos_calculation.jl")

#==============================================================================
Parameter Sweep
==============================================================================#

"""
    sweep_ldos(params::NanowireParams)

Sweep magnetic field and energy to compute Z => LDOS(E, B) map.

This is the main computational loop that evaluates LDOS at all (E, B, Z) points.

# Algorithm:
1. Build LDOS function ρ(E; B, ω, Z) for the system
2. Create grids for energy E, field B, and angular momentum Z
3. Evaluate ρ at all points using parallel map (pmap)
4. Organize results by Z sector

# Parallelization:
- Uses pmap to distribute (E, B, Z) evaluations across worker processes
- Progress bar shows completion status
- Efficient for large grids (300×300 takes ~15-30 min with 8 workers)

# Returns:
- E_vals: Complex energy grid (with small +iε for retarded GF)
- B_vals: Magnetic field grid (Tesla)
- LDOS: Dict mapping Z → LDOS(E, B) matrix for each angular momentum sector
"""
function sweep_ldos(params::NanowireParams)
    # Build the LDOS function for this parameter set
    ρ = wire_ldos_at_edge(params)
    
    # Energy and field grids
    E_vals = range(params.E_min, params.E_max, length = params.n_E) .+ 1e-3im  # Small +iε for retarded GF
    B_vals = range(params.B_min, params.B_max, length = params.n_B)
    Z_vals = -params.Z_max:params.Z_max  # Angular momentum sectors: -Z_max, ..., 0, ..., +Z_max

    # Create iterator over all (E, B, Z) combinations
    pts = Iterators.product(E_vals, B_vals, Z_vals)
    
    # Parallel evaluation: distribute work across workers
    # @showprogress: display progress bar
    # pmap: parallel map - each worker processes different (E, B, Z) points
    LDOS = @showprogress pmap(pts) do (E, B, Z)
        return ρ(E; B = B, ω = E, Z = Z)[1]  # Extract scalar LDOS value from 1×1 matrix
    end

    # Reshape to 3D array: (n_E, n_B, n_Z)
    LDOS = reshape(LDOS, size(pts)...)

    # Organize by Z sector: create dictionary Z → LDOS(E, B) matrix
    LDOS = Dict(
        Z => LDOS[:, :, iZ] for (iZ, Z) in enumerate(Z_vals)
    )

    return E_vals, B_vals, LDOS
end

# Run the calculation
println("\n" * "="^70)
println("RUNNING LDOS CALCULATION")
println("="^70)
println("Parameters:")
params = NanowireParams()
println("  Energy points: $(params.n_E)")
println("  Field points: $(params.n_B)")
println("  Z sectors: $(2*params.Z_max + 1) (from -$(params.Z_max) to $(params.Z_max))")
println("  Total evaluations: $(params.n_E * params.n_B * (2*params.Z_max + 1))")
println("\n" * "="^70)

# Time the actual sweep
println("Running parameter sweep...")
@time E_vals, B_vals, ldos_map = sweep_ldos(params)

# Clean up: remove worker processes
rmprocs(workers()...)

# Save results for later analysis
mkpath("outputs/data")
@save "outputs/data/ldos.jld2" E_vals B_vals ldos_map
println("\nData saved to: outputs/data/ldos.jld2")

#==============================================================================
Visualization
==============================================================================#

"""
    plot_ldos_map(E_vals, B_vals, ldos_map)

Create publication-quality heatmap of LDOS(E, B).

This function visualizes the computed LDOS as a 2D heatmap showing:
- X-axis: Magnetic field B (Tesla)
- Y-axis: Energy E (meV)
- Color: LDOS intensity (logarithmic scale)

# Features shown in the plot:
- Induced superconducting gap (dark region near E = 0)
- Caroli-de Gennes-Matricon bound states (bright spots in gap)
- Subgap structure evolution with magnetic field
- Particle-hole symmetry (plot is symmetric in energy)

# Processing:
1. Sum LDOS over all Z sectors (total LDOS)
2. Symmetrize in energy (use particle-hole symmetry)
3. Plot with thermal colormap (dark = low LDOS, bright = high LDOS)
4. Save as PDF for publication
"""
function plot_ldos_map(E_vals, B_vals, ldos_map)
    
    fig = Figure(size = (800, 450), fontsize = 20)
    ax = Axis(fig[1, 1],
        xlabel = "Magnetic Field (T)",
        ylabel = "Energy (meV)",
    )

    # Prepare energy range: symmetrize using particle-hole symmetry
    ωrng = real.(E_vals)
    ωrng = vcat(ωrng, -reverse(ωrng)[2:end])    # Add negative energies (mirror)
    
    # Sum LDOS over all Z sectors
    LDOS = sum(values(ldos_map))'               # Sum Dict values, transpose for plotting
    LDOS = cat(LDOS, reverse(LDOS, dims = 2)[:, 2:end], dims = 2)  # Mirror in energy

    # Create heatmap
    heatmap!(ax, B_vals, ωrng, LDOS,
        colormap = :thermal,                    # Dark (low) → bright (high)
        colorrange = (1e-4, 2e-2)              # Logarithmic-like range
    )
    
    # Add colorbar
    Colorbar(fig[1, 2], 
        colormap = :thermal, 
        limits = (0, 1), 
        ticks = [0, 1], 
        label = L"LDOS (arb. units)", 
        width = 20, 
        labelpadding = -15
    )
    
    colgap!(fig.layout, 5)
    
    # Save figure
    mkpath("outputs/figures")
    save("outputs/figures/ldos_heatmap.pdf", fig)
    println("\nFigure saved to: outputs/figures/ldos_heatmap.pdf")
    
    return fig
end

# Create plot
fig = plot_ldos_map(E_vals, B_vals, ldos_map)
fig
