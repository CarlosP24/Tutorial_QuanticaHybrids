
# Helper Functions
# Unit conversion utility for magnetic field calculations

"""
    B_to_flux(B::Real, R::Real)

Convert magnetic field (Tesla) to flux quantum units.

For a circular cross-section of radius R (in nm):
- Φ/Φ₀ = B·A/Φ₀ where A = πR²
"""
function B_to_flux(B::Real, R::Real)
    Φ₀ = 2.067833848e-15  # Flux quantum in Wb
    A = π * (R * 1e-9)^2  # Area in m² (convert R from nm to m)
    return (B * A) / Φ₀
end

