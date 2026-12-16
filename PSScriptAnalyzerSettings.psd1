@{
    # Report real bugs (Error) and substantive style issues (Warning).
    Severity = @('Error', 'Warning')

    ExcludeRules = @(
        # Panacea's scripts are interactive technician tools: colored Write-Host is
        # deliberate console UI, not stray debug output. Everything else stays on.
        'PSAvoidUsingWriteHost'
    )
}
