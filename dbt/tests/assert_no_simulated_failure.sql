-- Fails only when run with --vars '{simulate_failure: true}' (dbt_build.yml input, tests the pipeline alert).
select 1 as simulated_failure
where {{ var('simulate_failure', false) }}
