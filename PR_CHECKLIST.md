# PR Submission Checklist

## Before Submitting

- [ ] Test `quantica_example.jl` runs successfully
- [ ] Commit and push all changes to your Tutorial_QuanticaHybrids repo
- [ ] Verify all links in README work
- [ ] Review PR_DESCRIPTION.md one more time

## Fork and Branch

- [ ] Fork pablosanjose/Quantica.jl on GitHub
- [ ] Clone your fork locally
- [ ] Create feature branch: `add-hybrid-nanowire-example`

## Make Changes

- [ ] Edit `docs/src/examples.md` with new content
- [ ] Commit with descriptive message
- [ ] Push to your fork

## Submit PR

- [ ] Go to your fork on GitHub
- [ ] Click "Compare & pull request"
- [ ] Fill in title and description
- [ ] Double-check base/head branches
- [ ] Submit!

## After Submission

- [ ] Respond to any questions or review comments
- [ ] Make requested changes if any
- [ ] Be patient - reviews can take time

---

**Quick Reference:**

Your repo: `https://github.com/CarlosP24/Tutorial_QuanticaHybrids`  
Target repo: `https://github.com/pablosanjose/Quantica.jl`  
File to edit: `docs/src/examples.md`  
Branch name: `add-hybrid-nanowire-example`

**PR Title:**
```
Add hybrid nanowire LDOS example to documentation
```

**Short PR Description (if you want something briefer than PR_DESCRIPTION.md):**
```
This PR adds the first example to the Examples section of the documentation, 
demonstrating LDOS calculations for superconductor-semiconductor hybrid 
nanowires.

The example showcases several advanced Quantica.jl features not currently 
demonstrated in the tutorials:
- Semi-infinite Green's functions (Schur decomposition)  
- Self-energy modifiers for proximity effects
- Complex parametric Hamiltonians
- Multi-parameter sweeps

Full repository: https://github.com/CarlosP24/Tutorial_QuanticaHybrids  
Documentation: [QUANTICA_EXAMPLE.md](https://github.com/CarlosP24/Tutorial_QuanticaHybrids/blob/main/QUANTICA_EXAMPLE.md)  
Physics reference: [PRL 134, 206302 (2025)](https://link.aps.org/doi/10.1103/PhysRevLett.134.206302)

The code is self-contained, heavily documented, and runs in ~30 seconds.
```
