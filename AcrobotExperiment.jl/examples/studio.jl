using SRTGateway.Profiles
save(joinpath(@__DIR__, "studio.json"), Dashboard("acrobot","Acrobot",Dict("theta1"=>"rad","theta2"=>"rad"),[
    Metric("a","Shoulder","theta1"),Metric("b","Second link","theta2"),
    Scene("arm","Link motion","theta1","theta2";model="links",lengths=[1.,1.]),
    Series("angles","Absolute angles","theta1","theta2")]))
