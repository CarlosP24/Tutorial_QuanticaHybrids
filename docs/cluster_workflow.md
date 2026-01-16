# Cluster Computing Workflow with Julia and Slurm

This guide explains how to run large-scale Quantica.jl calculations on HPC clusters using Slurm job scheduling. It's based on the [slurm_julia_block](https://github.com/CarlosP24/slurm_julia_block) template.

## 🎯 When to Use Cluster Computing

**Run locally if:**
- Single calculation with moderate size
- Interactive exploration
- Development and debugging

**Use cluster if:**
- Parameter sweeps (many calculations)
- Large system sizes (> 1000 sites)
- Long computation times (> 1 hour)
- Need for massive parallelization

## 📋 Prerequisites

1. **Access to an HPC cluster** with:
   - Slurm workload manager
   - Julia support (or ability to install it)
   
2. **SSH access** configured for passwordless login:
   ```bash
   ssh your_cluster
   ```

3. **Basic Linux knowledge**: navigating directories, editing files

## 🏗️ Project Structure for Cluster Computing

Extend the local tutorial structure with cluster-specific files:

```
Tutorial_QuanticaHybrids/
├── config/
│   ├── clusters.yaml      # Cluster configurations
│   ├── prologue.sh        # Environment setup script
│   ├── prologue.jl        # Julia environment setup
│   └── epilogue.sh        # Job monitoring script
├── bin/
│   ├── launcher.jl        # Slurm-aware Julia launcher
│   └── launcher.sh        # Auto-generated sbatch script
├── src/
│   └── main.jl            # Your main computation
├── Makefile               # Deployment and job management
└── data/                  # Results (synced back)
```

## ⚙️ Step 1: Configure Your Cluster

Create `config/clusters.yaml` with your cluster details:

```yaml
# Example for a generic cluster
my_cluster:
  short: cluster1              # SSH alias (from ~/.ssh/config)
  host: cluster.university.edu # Hostname
  path: /home/username/scratch # Working directory on cluster
  
  # Slurm parameters
  partition: compute           # Queue/partition name
  ntasks_per_node: 32         # Tasks per node
  nodes: 2                    # Number of nodes
  cpus_per_task: 1            # CPUs per task
  mem_per_cpu: 4G             # Memory per CPU
  time: 24:00:00              # Time limit (HH:MM:SS)
  
  # Email notifications (optional)
  mail_user: your.email@university.edu
  mail_type: END,FAIL

# Another cluster (e.g., your institution's HPC)
esbirro:
  short: es1
  host: esbirro.icmm.csic.es
  path: /home/carlos/calculations
  partition: long
  ntasks_per_node: 48
  nodes: 4
  cpus_per_task: 1
  mem_per_cpu: 2G
  mail_user: carlos.paya@csic.es
  mail_type: BEGIN,END,FAIL
```

### SSH Configuration

Add to your `~/.ssh/config`:

```
Host cluster1
    HostName cluster.university.edu
    User your_username
    IdentityFile ~/.ssh/id_rsa

Host es1
    HostName esbirro.icmm.csic.es
    User carlos
    IdentityFile ~/.ssh/id_ed25519
```

Test connection:
```bash
ssh cluster1
```

## 📝 Step 2: Prepare Your Calculation Code

### src/main.jl

This is your main computation script, adapted for cluster execution:

```julia
using JLD2
@everywhere begin
    using Quantica, FullShell
    using ProgressMeter, Parameters
    
    # Include your functions
    include("builders.jl")
    include("calculations.jl")
end

## Main calculation
function run_calculation(params_key)
    @info "Starting calculation: $params_key"
    
    # Load parameters
    params = get_params(params_key)
    
    # Run calculation
    results = calculate_ldos(params)
    
    # Save results
    mkpath("data")
    save("data/$(params_key).jld2", "results", results)
    
    @info "Completed: $params_key"
end

# Get parameter key from command line
params_key = ARGS[1]
run_calculation(params_key)
```

### bin/launcher.jl

This script sets up distributed computing on Slurm nodes:

```julia
#!/usr/bin/env -S julia --project

## Julia setup for Slurm
script_path = ENV["SLURM_SUBMIT_DIR"]

using Distributed, SlurmClusterManager

# Add worker processes on all allocated nodes
@time addprocs(SlurmManager())

@info "Running on $(nworkers()) workers"

## Run your main code
include("$(script_path)/src/main.jl")

## Cleanup
rmprocs(workers()...)
```

## 🚀 Step 3: Deploy and Run

### Using the Makefile

The Makefile automates deployment, job generation, and result synchronization.

#### Deploy code to cluster:

```bash
make CLUSTER=my_cluster deploy
```

This syncs your local code to the cluster's working directory.

#### Run a calculation:

```bash
make CLUSTER=my_cluster ARG="param1" run
```

What happens:
1. Generates `bin/launcher.sh` with Slurm directives
2. Deploys code to cluster
3. Submits job to Slurm queue
4. Monitors job progress
5. Syncs results back when done

#### Run parameter sweep:

For multiple calculations, pass a file with parameters:

```bash
# Create parameter file
echo "param1" > params.txt
echo "param2" >> params.txt
echo "param3" >> params.txt

# Run all
make CLUSTER=my_cluster ARG=params.txt run
```

This submits a Slurm array job.

### Manual Submission (Without Makefile)

If you prefer manual control:

```bash
# 1. SSH to cluster
ssh cluster1

# 2. Navigate to working directory
cd ~/calculations/Tutorial_QuanticaHybrids

# 3. Generate launcher
bash config/prologue.sh param1

# 4. Submit job
sbatch bin/launcher.sh

# 5. Monitor
squeue -u $USER
tail -f logs/*.out
```

## 📊 Step 4: Monitor and Retrieve Results

### Check job status:

```bash
squeue -u your_username
```

Output:
```
JOBID PARTITION     NAME     USER ST       TIME  NODES
12345   compute param1   carlos  R      10:00      2
```

### View logs:

Logs are in `logs/JOBID_ARRAYID.out`:

```bash
tail -f logs/12345_1.out
```

### Sync results back:

```bash
make CLUSTER=my_cluster sync
```

This downloads `data/` from the cluster to your local machine.

### Cancel a job:

```bash
scancel JOBID
```

## 🛠️ Customization

### Modify Slurm Parameters

Edit `config/clusters.yaml` to change:
- Number of nodes
- Memory allocation
- Time limits
- Email notifications

### Add Custom Environment Setup

Edit `config/prologue.sh`:

```bash
#!/bin/bash

# Load modules (cluster-specific)
module load julia/1.11
module load intel-mkl

# Set Julia depot (package cache)
export JULIA_DEPOT_PATH="$HOME/.julia_cluster"

# Set number of threads
export JULIA_NUM_THREADS=$SLURM_CPUS_PER_TASK

# Custom environment variables
export OMP_NUM_THREADS=1
```

### Adjust Julia Package Setup

Edit `config/prologue.jl`:

```julia
using Pkg

# Ensure specific package versions
Pkg.add(url="https://github.com/CarlosP24/FullShell.jl", rev="main")
Pkg.add(name="Quantica", version="0.12")

# Precompile for faster startup
Pkg.precompile()
```

## 💡 Best Practices

### 1. Test Locally First

Always test on your laptop before submitting to cluster:

```bash
julia --project=. src/main.jl param1
```

### 2. Use Checkpointing

Save intermediate results to resume if job fails:

```julia
function calculate_ldos(params)
    checkpoint_file = "data/checkpoint_$(params.id).jld2"
    
    if isfile(checkpoint_file)
        @info "Resuming from checkpoint"
        results = load(checkpoint_file, "results")
    else
        results = initialize_results()
    end
    
    for i in results.completed_index:params.total_steps
        # Do calculation
        results = update_results(results, i)
        
        # Save checkpoint every 100 steps
        if i % 100 == 0
            save(checkpoint_file, "results", results)
        end
    end
    
    return results
end
```

### 3. Use Progress Monitoring

Add progress output that appears in logs:

```julia
using ProgressMeter

@showprogress dt=10 desc="Computing LDOS: " for i in 1:N
    # calculation
end
```

### 4. Handle Errors Gracefully

```julia
try
    results = calculate_ldos(params)
    save("data/success_$(params.id).jld2", "results", results)
catch e
    @error "Calculation failed" exception=e
    save("data/failed_$(params.id).jld2", "error", string(e))
    exit(1)
end
```

### 5. Optimize Memory Usage

```julia
# Clear unnecessary data
GC.gc()  # Garbage collection

# Use memory-efficient types
results = Array{Float32}(undef, N, M)  # Float32 instead of Float64

# Preallocate arrays
ldos_map = zeros(Float64, length(B_range), length(ω_range))
```

## 🔍 Troubleshooting

### Job Pending Forever

Check reason:
```bash
squeue -u $USER -o "%.18i %.9P %.8j %.8u %.2t %.10M %.6D %.20R"
```

Common reasons:
- `Resources`: Cluster busy, wait
- `Priority`: Low priority, increase in clusters.yaml
- `QOSMaxJobsPerUser`: Too many jobs, wait for some to finish

### Out of Memory Error

In `logs/*.out`:
```
slurmstepd: error: Detected 1 oom-kill event(s) in step
```

Solutions:
- Increase `mem_per_cpu` in clusters.yaml
- Reduce problem size
- Optimize memory usage

### Job Times Out

Increase time limit in clusters.yaml:
```yaml
time: 48:00:00  # 48 hours
```

Or split into smaller jobs.

### Package Version Conflicts

On cluster, update packages:
```bash
julia --project=. -e 'using Pkg; Pkg.update()'
```

Or specify exact versions in Project.toml.

## 📚 Example Workflow

Complete example for LDOS calculation with parameter sweep:

### 1. Define parameters (src/parameters.jl):

```julia
function get_params(key)
    params_dict = Dict(
        "wire1" => (R=50, μ=30, Δ=0.2, B_max=1.0),
        "wire2" => (R=50, μ=40, Δ=0.2, B_max=1.0),
        "wire3" => (R=50, μ=50, Δ=0.2, B_max=1.0),
    )
    return params_dict[key]
end
```

### 2. Create parameter file:

```bash
echo -e "wire1\nwire2\nwire3" > params.txt
```

### 3. Deploy and run:

```bash
make CLUSTER=my_cluster ARG=params.txt run
```

### 4. Monitor progress:

```bash
watch -n 10 'squeue -u $USER'
```

### 5. Download results:

```bash
make CLUSTER=my_cluster sync
```

### 6. Analyze locally:

```julia
using JLD2
results1 = load("data/wire1.jld2", "results")
results2 = load("data/wire2.jld2", "results")
results3 = load("data/wire3.jld2", "results")

# Compare results
plot_comparison(results1, results2, results3)
```

## 🔗 Resources

- **slurm_julia_block Template**: https://github.com/CarlosP24/slurm_julia_block
- **Slurm Documentation**: https://slurm.schedmd.com/
- **SlurmClusterManager.jl**: https://github.com/kleinhenz/SlurmClusterManager.jl
- **Julia Distributed Computing**: https://docs.julialang.org/en/v1/manual/distributed-computing/

## 📋 Quick Reference

```bash
# Deploy code
make CLUSTER=<name> deploy

# Run single calculation
make CLUSTER=<name> ARG="param" run

# Run parameter sweep
make CLUSTER=<name> ARG=params.txt run

# Sync results
make CLUSTER=<name> sync

# Check jobs
squeue -u $USER

# Cancel job
scancel JOBID

# View logs
tail -f logs/JOBID_*.out

# SSH to cluster
ssh <cluster_short_name>
```

---

**Next**: Return to [README.md](../README.md) or continue with the tutorials!
