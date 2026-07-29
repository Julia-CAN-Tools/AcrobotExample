using AcrobotMIL

result = simulate()
output = save_plot(joinpath(@__DIR__, "acrobot_results.png"), result)
println("Completed $(length(result.time)) samples over $(result.time[end]) seconds.")
println("Saved GLMakie plot to $output")
