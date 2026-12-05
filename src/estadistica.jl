function ic95(xs; remuestreos = 2000, rng = MersenneTwister(0))
    n = length(xs)
    medias = [mean(xs[rand(rng, 1:n, n)]) for _ in 1:remuestreos]
    quantile(medias, 0.025), quantile(medias, 0.975)
end

function con_ic(xs)
    xs = filter(!isnan, Float64.(xs))
    isempty(xs) && return "—"
    lo, hi = ic95(xs)
    @sprintf("%.1f [%.1f, %.1f]", mean(xs), lo, hi)
end
