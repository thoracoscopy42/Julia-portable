using Random, Statistics, LinearAlgebra
using Distributions, Plots, StatsBase
using DataFrames, XLSX
using Roots, QuadGK, Optim, HypothesisTests

dt = 0.001
t = 0:dt:2

dW = sqrt(dt) * randn(2000)
W = [0; cumsum(dW)]

# Statystyka
println("Mean: ", mean(W))
println("Variance: ", var(W))
println("CDF: ", cdf(Normal(), 2))

# Excel
df = DataFrame(Time=collect(t), SBM=W)

XLSX.writetable("test.xlsx", df;
    sheetname="SBM", overwrite=true)

# Wykres
p = plot(t, W, title="SBM", legend=false)
savefig(p, "test.png")
display(p)

println("TEST OK")
readline()