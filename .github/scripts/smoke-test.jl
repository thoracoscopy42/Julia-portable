using Random, Statistics, LinearAlgebra
using Distributions, Plots, StatsBase, DataFrames, XLSX
using Roots, QuadGK, Optim, HypothesisTests

Random.seed!(42)
t = 0:0.001:2
W = [0; cumsum(sqrt(0.001) * randn(2000))]
@assert length(W) == length(t)
@assert isapprox(cdf(Normal(), 2), 0.9772498680518208)
println("Package imports and Brownian motion OK")

mktempdir() do dir
    df = DataFrame(Time=collect(t), SBM=W)
    xlsx = joinpath(dir, "test.xlsx")
    XLSX.writetable(xlsx, df; sheetname="SBM", overwrite=true)
    @assert nrow(DataFrame(XLSX.readtable(xlsx, "SBM"))) == 2001
    println("Excel round-trip OK")
    png = joinpath(dir, "test.png")
    savefig(plot(t, W; legend=false), png)
    @assert filesize(png) > 0
    println("PNG export OK")
end
println("TEST OK")
