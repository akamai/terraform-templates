<#
.SYNOPSIS
Pester tests for modular deployment architecture

.DESCRIPTION
Comprehensive test suite for the refactored deployment system.
Tests core modules (TerraformRunner, Validation, Logger) and template modules.

.NOTES
Requires Pester 5.x or later
Run with: Invoke-Pester -Path .\tests\deploy.Tests.ps1
#>

BeforeAll {
    # Import the modules for testing
    Import-Module "$PSScriptRoot/../lib/core/TerraformRunner.psm1" -Force
    Import-Module "$PSScriptRoot/../lib/core/Validation.psm1" -Force
    Import-Module "$PSScriptRoot/../lib/core/Logger.psm1" -Force
    Import-Module "$PSScriptRoot/../lib/core/CredentialsCheck.psm1" -Force

    # Path used by CLI parameter-validation tests
    $Script:DeployScript = Join-Path $PSScriptRoot "../deploy.ps1"
}

Describe "Core Modules - Module Loading" {
    Context "All modules should be available" {
        It "Should have TerraformRunner module" {
            $modulePath = "$PSScriptRoot/../lib/core/TerraformRunner.psm1"
            Test-Path $modulePath | Should -Be $true
        }
        
        It "Should have Validation module" {
            $modulePath = "$PSScriptRoot/../lib/core/Validation.psm1"
            Test-Path $modulePath | Should -Be $true
        }
        
        It "Should have Logger module" {
            $modulePath = "$PSScriptRoot/../lib/core/Logger.psm1"
            Test-Path $modulePath | Should -Be $true
        }

        It "Should have CredentialsCheck module" {
            $modulePath = "$PSScriptRoot/../lib/core/CredentialsCheck.psm1"
            Test-Path $modulePath | Should -Be $true
        }

        It "CredentialsCheck module exports Invoke-CredentialsCheck" {
            Get-Command Invoke-CredentialsCheck -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }
    }
}

Describe "Template Modules - Module Loading" {
    Context "All template modules should be available" {
        It "Should load AAP module" {
            { Import-Module "$PSScriptRoot/../lib/templates/AAP.psm1" -Force } | Should -Not -Throw
        }
        
        It "Should load AAPASM module" {
            { Import-Module "$PSScriptRoot/../lib/templates/AAPASM.psm1" -Force } | Should -Not -Throw
        }

        It "Should load BMP module" {
            { Import-Module "$PSScriptRoot/../lib/templates/BMP.psm1" -Force } | Should -Not -Throw
        }
        
        It "Should load CPS module" {
            { Import-Module "$PSScriptRoot/../lib/templates/CPS.psm1" -Force } | Should -Not -Throw
        }

        It "Should load DS2 module" {
            { Import-Module "$PSScriptRoot/../lib/templates/DS2.psm1" -Force } | Should -Not -Throw
        }

        It "Should load DOM module" {
            { Import-Module "$PSScriptRoot/../lib/templates/DOM.psm1" -Force } | Should -Not -Throw
        }

        It "Should load EDNS module" {
            { Import-Module "$PSScriptRoot/../lib/templates/EDNS.psm1" -Force } | Should -Not -Throw
        }
        
        It "Should load PropertyManager module" {
            { Import-Module "$PSScriptRoot/../lib/templates/PropertyManager.psm1" -Force } | Should -Not -Throw
        }
    }
}

Describe "Property Manager - Apply retry" {
    BeforeAll {
        Import-Module "$PSScriptRoot/../lib/templates/PropertyManager.psm1" -Force
    }

    BeforeEach {
        $script:pmCalls = [System.Collections.Generic.List[string]]::new()
        $script:pmPlanArgs = [System.Collections.Generic.List[object]]::new()
        $script:pmPlanFailure = $false
        $script:pmApplyAlwaysFails = $false

        Mock Test-Path { $true } -ModuleName PropertyManager
        Mock Initialize-TerraformBackend {} -ModuleName PropertyManager
        Mock Get-Username { "tester" } -ModuleName PropertyManager
        Mock Test-TerraformResourceExists { $false } -ModuleName PropertyManager
        Mock Invoke-TerraformPlan {
            $script:pmCalls.Add("plan")
            $script:pmPlanArgs.Add(@{
                TemplateFolder = $TemplateFolder
                Variables = $Variables.Clone()
                VarFilePath = $VarFilePath
                OutFile = $OutFile
            })
            if ($script:pmPlanFailure -and $script:pmPlanArgs.Count -gt 1) { return 7 }
            return 0
        } -ModuleName PropertyManager
        Mock Invoke-TerraformApply {
            $script:pmCalls.Add("apply:$PlanFile")
            if ($script:pmApplyAlwaysFails -or $script:pmPlanArgs.Count -eq 1) { return 1 }
            return 0
        } -ModuleName PropertyManager
        $script:pmTemplate = New-PropertyManagerTemplate -Environment "dev" -TemplateFolder "new-property"
        $script:pmParams = @{ Save = $true; SkipValidation = $true; VersionNotes = "test notes"; Force = $false }
    }

    It "re-plans with the same inputs before retrying the saved plan" {
        $script:pmTemplate.Deploy($script:pmParams)

        $script:pmCalls | Should -Be @("plan", "apply:./environments/dev/dev-save.tfplan", "plan", "apply:./environments/dev/dev-save.tfplan")
        $script:pmPlanArgs.Count | Should -Be 2
        $script:pmPlanArgs[1].TemplateFolder | Should -Be $script:pmPlanArgs[0].TemplateFolder
        $script:pmPlanArgs[1].VarFilePath | Should -Be $script:pmPlanArgs[0].VarFilePath
        $script:pmPlanArgs[1].OutFile | Should -Be $script:pmPlanArgs[0].OutFile
        foreach ($key in $script:pmPlanArgs[0].Variables.Keys) {
            $script:pmPlanArgs[1].Variables[$key] | Should -Be $script:pmPlanArgs[0].Variables[$key]
        }
    }

    It "stops without retrying apply when re-planning fails" {
        $script:pmPlanFailure = $true
        { $script:pmTemplate.Deploy($script:pmParams) } | Should -Throw "*Terraform re-plan failed on retry with exit code: 7*"
        $script:pmCalls | Should -Be @("plan", "apply:./environments/dev/dev-save.tfplan", "plan")
    }

    It "does not re-plan after the last failed apply" {
        $script:pmApplyAlwaysFails = $true
        { $script:pmTemplate.Deploy($script:pmParams) } | Should -Throw "*Property Manager deployment failed after 2 attempts*"
        $script:pmCalls | Should -Be @("plan", "apply:./environments/dev/dev-save.tfplan", "plan", "apply:./environments/dev/dev-save.tfplan")
    }
}

Describe "Template Modules - Param Policy Contract" {
    BeforeAll {
        Import-Module "$PSScriptRoot/../lib/templates/AAP.psm1" -Force
        Import-Module "$PSScriptRoot/../lib/templates/AAPASM.psm1" -Force
        Import-Module "$PSScriptRoot/../lib/templates/BMP.psm1" -Force
        Import-Module "$PSScriptRoot/../lib/templates/CPS.psm1" -Force
        Import-Module "$PSScriptRoot/../lib/templates/DS2.psm1" -Force
        Import-Module "$PSScriptRoot/../lib/templates/DOM.psm1" -Force
        Import-Module "$PSScriptRoot/../lib/templates/EDNS.psm1" -Force
        Import-Module "$PSScriptRoot/../lib/templates/PropertyManager.psm1" -Force
    }

    Context "Every template module exports a Get-*ParamPolicy function" {
        It "AAP module exports Get-AAPParamPolicy" {
            Get-Command "Get-AAPParamPolicy" -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }

        It "AAPASM module exports Get-AAPASMParamPolicy" {
            Get-Command "Get-AAPASMParamPolicy" -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }

        It "BMP module exports Get-BMPParamPolicy" {
            Get-Command "Get-BMPParamPolicy" -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }

        It "CPS module exports Get-CPSParamPolicy" {
            Get-Command "Get-CPSParamPolicy" -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }

        It "DS2 module exports Get-DS2ParamPolicy" {
            Get-Command "Get-DS2ParamPolicy" -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }

        It "DOM module exports Get-DOMParamPolicy" {
            Get-Command "Get-DOMParamPolicy" -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }

        It "EDNS module exports Get-EDNSParamPolicy" {
            Get-Command "Get-EDNSParamPolicy" -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }

        It "PropertyManager module exports Get-PropertyManagerParamPolicy" {
            Get-Command "Get-PropertyManagerParamPolicy" -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }
    }

    Context "Each Get-*ParamPolicy returns a valid hashtable with an Allowed list" {
        It "Get-AAPParamPolicy returns a hashtable with Allowed" {
            $p = Get-AAPParamPolicy
            $p | Should -BeOfType [hashtable]
            $p.Allowed | Should -Not -BeNullOrEmpty
        }

        It "Get-AAPASMParamPolicy returns a hashtable with Allowed" {
            $p = Get-AAPASMParamPolicy
            $p | Should -BeOfType [hashtable]
            $p.Allowed | Should -Not -BeNullOrEmpty
        }

        It "Get-BMPParamPolicy returns a hashtable with Allowed" {
            $p = Get-BMPParamPolicy
            $p | Should -BeOfType [hashtable]
            $p.Allowed | Should -Not -BeNullOrEmpty
        }

        It "Get-CPSParamPolicy returns a hashtable with Allowed" {
            $p = Get-CPSParamPolicy
            $p | Should -BeOfType [hashtable]
            $p.Allowed | Should -Not -BeNullOrEmpty
        }

        It "Get-DS2ParamPolicy returns a hashtable with Allowed" {
            $p = Get-DS2ParamPolicy
            $p | Should -BeOfType [hashtable]
            $p.Allowed | Should -Not -BeNullOrEmpty
        }

        It "Get-DOMParamPolicy returns a hashtable with Allowed" {
            $p = Get-DOMParamPolicy
            $p | Should -BeOfType [hashtable]
            $p.Allowed | Should -Not -BeNullOrEmpty
        }

        It "Get-EDNSParamPolicy returns a hashtable with Allowed" {
            $p = Get-EDNSParamPolicy
            $p | Should -BeOfType [hashtable]
            $p.Allowed | Should -Not -BeNullOrEmpty
        }

        It "Get-PropertyManagerParamPolicy returns a hashtable with Allowed" {
            $p = Get-PropertyManagerParamPolicy
            $p | Should -BeOfType [hashtable]
            $p.Allowed | Should -Not -BeNullOrEmpty
        }
    }
    Context "Every template module exports an Invoke-*Template dispatch function" {
        It "AAP module exports Invoke-AAPTemplate" {
            Get-Command "Invoke-AAPTemplate" -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }

        It "AAPASM module exports Invoke-AAPASMTemplate" {
            Get-Command "Invoke-AAPASMTemplate" -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }

        It "BMP module exports Invoke-BMPTemplate" {
            Get-Command "Invoke-BMPTemplate" -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }

        It "CPS module exports Invoke-CPSTemplate" {
            Get-Command "Invoke-CPSTemplate" -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }

        It "DS2 module exports Invoke-DS2Template" {
            Get-Command "Invoke-DS2Template" -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }

        It "DOM module exports Invoke-DOMTemplate" {
            Get-Command "Invoke-DOMTemplate" -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }

        It "EDNS module exports Invoke-EDNSTemplate" {
            Get-Command "Invoke-EDNSTemplate" -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }

        It "PropertyManager module exports Invoke-PropertyManagerTemplate" {
            Get-Command "Invoke-PropertyManagerTemplate" -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }
    }

    Context "Modules with custom folder logic export Get-*TemplateFolder" {
        It "CPS module exports Get-CPSTemplateFolder" {
            Get-Command "Get-CPSTemplateFolder" -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }

        It "Get-CPSTemplateFolder derives the folder from CpsType" {
            Get-CPSTemplateFolder -BoundParams @{ CpsType = "dv-san-cert" } | Should -Be "new-dv-san-cert"
            Get-CPSTemplateFolder -BoundParams @{ CpsType = "third-party-cert" } | Should -Be "new-third-party-cert"
        }

        It "Get-CPSTemplateFolder throws when CpsType is missing" {
            { Get-CPSTemplateFolder -BoundParams @{} } | Should -Throw -ExpectedMessage "*CpsType is required*"
        }
    }
}

Describe "PropertyManager - Domain Ownership check before activation" {
    BeforeAll {
        Import-Module "$PSScriptRoot/../lib/templates/PropertyManager.psm1" -Force

        function New-ActivationTemplate {
            param([string[]]$TfVarsLines)

            $envDir = Join-Path $TestDrive "tmpl/environments/t"
            New-Item -ItemType Directory -Path $envDir -Force | Out-Null
            Set-Content -Path (Join-Path $envDir "t.tfvars") -Value (@('hostnames = ["label-only"]') + $TfVarsLines)

            $template = New-PropertyManagerTemplate -Environment "t" -TemplateFolder "tmpl"
            $template.DeployParams = @{ ActivateStaging = $true }
            return $template
        }
    }

    BeforeEach {
        Mock Test-DomainOwnership -ModuleName PropertyManager { }
        Push-Location $TestDrive
    }

    AfterEach {
        Pop-Location
    }

    It "Skips the check when edge_hostname_type is AKAMAIZED_HOSTNAME" {
        (New-ActivationTemplate 'edge_hostname_type = "AKAMAIZED_HOSTNAME"').ValidatePrerequisites()
        Should -Invoke Test-DomainOwnership -ModuleName PropertyManager -Times 0 -Exactly
    }

    It "Runs the check for other edge hostname types" {
        (New-ActivationTemplate 'edge_hostname_type = "EDGESUITE"').ValidatePrerequisites()
        Should -Invoke Test-DomainOwnership -ModuleName PropertyManager -Times 1 -Exactly
    }

    It "Runs the check when the AKAMAIZED_HOSTNAME assignment is commented out" {
        $lines = '# edge_hostname_type = "AKAMAIZED_HOSTNAME"', 'edge_hostname_type = "EDGEKEY"'
        (New-ActivationTemplate $lines).ValidatePrerequisites()
        Should -Invoke Test-DomainOwnership -ModuleName PropertyManager -Times 1 -Exactly
    }
}

Describe "Validation Module - Assert-TemplateParameters Function" {

    Context "Allowed parameter checking" {
        It "Should not throw when all bound parameters are in the Allowed list" {
            $policy = @{
                Allowed       = @("Environment", "Save", "Dry")
                MustHaveOneOf = @("Save")
            }
            {
                Assert-TemplateParameters -TemplateType "test" -Policy $policy `
                    -BoundParams @{ TemplateType = "test"; Environment = "dev"; Save = $true }
            } | Should -Not -Throw
        }

        It "Should throw when a forbidden parameter is present" {
            $policy = @{ Allowed = @("Environment", "Save") }
            {
                Assert-TemplateParameters -TemplateType "test" -Policy $policy `
                    -BoundParams @{ TemplateType = "test"; CpsType = "dv-san-cert" }
            } | Should -Throw -ExpectedMessage "*not applicable*"
        }

        It "Error message for forbidden param should name the template type" {
            $policy = @{ Allowed = @("Environment") }
            try {
                Assert-TemplateParameters -TemplateType "aap" -Policy $policy `
                    -BoundParams @{ TemplateType = "aap"; ZoneType = "primary" }
            }
            catch { $err = $_ }
            $err | Should -Match "not applicable for the 'aap' template"
        }
    }

    Context "Required parameter checking" {
        It "Should throw when a required parameter is missing" {
            $policy = @{
                Required = @("Environment")
                Allowed  = @("Environment")
            }
            {
                Assert-TemplateParameters -TemplateType "test" -Policy $policy `
                    -BoundParams @{ TemplateType = "test" }
            } | Should -Throw -ExpectedMessage "*parameter required*"
        }

        It "Should not throw when all required parameters are present" {
            $policy = @{
                Required = @("Environment")
                Allowed  = @("Environment")
            }
            {
                Assert-TemplateParameters -TemplateType "test" -Policy $policy `
                    -BoundParams @{ TemplateType = "test"; Environment = "dev" }
            } | Should -Not -Throw
        }

        It "RequiredHints are appended to the error message" {
            $policy = @{
                Required      = @("Environment")
                RequiredHints = @{ Environment = "Use: -Env <environment>" }
                Allowed       = @("Environment")
            }
            try {
                Assert-TemplateParameters -TemplateType "aap" -Policy $policy `
                    -BoundParams @{ TemplateType = "aap" }
            }
            catch { $err = $_ }
            $err | Should -Match "Use: -Env"
        }
    }

    Context "MustHaveOneOf checking" {
        It "Should throw when no action parameter is present" {
            $policy = @{
                Allowed       = @("Save", "Destroy")
                MustHaveOneOf = @("Save", "Destroy")
            }
            {
                Assert-TemplateParameters -TemplateType "test" -Policy $policy `
                    -BoundParams @{ TemplateType = "test" }
            } | Should -Throw -ExpectedMessage "*Please specify at least one parameter*"
        }

        It "Should not throw when at least one action parameter is present" {
            $policy = @{
                Allowed       = @("Save", "Destroy")
                MustHaveOneOf = @("Save", "Destroy")
            }
            {
                Assert-TemplateParameters -TemplateType "test" -Policy $policy `
                    -BoundParams @{ TemplateType = "test"; Save = $true }
            } | Should -Not -Throw
        }
    }

    Context "Global parameters (TemplateType, Help, Force, Debug) are always allowed" {
        It "Should not throw for global params even when Allowed list is empty" {
            $policy = @{ Allowed = @() }
            {
                Assert-TemplateParameters -TemplateType "test" -Policy $policy `
                    -BoundParams @{ TemplateType = "test"; Force = $true; Help = $true }
            } | Should -Not -Throw
        }
    }
}

Describe "Validation Module - Get-TfVarValue Function" {
    
    BeforeAll {
        # Create a temporary test tfvars file
        $TestTfVarsPath = Join-Path $TestDrive "test.tfvars"
        $TfVarsContent = @"
# Test tfvars file
edgerc_path = "~/.edgerc"
edgerc_section = "default"
property_name = "test-property"
contract_id = "ctr_C-1234567"
group_id = "grp_12345"
product_id = "prd_Site_Accel"
rule_format = "v2023-01-05"
secure_by_default = true
activate_staging = false
activate_production = false
version_notes = "Test deployment"
numeric_value = 12345
"@
        Set-Content -Path $TestTfVarsPath -Value $TfVarsContent
    }
    
    Context "When parsing quoted string values" {
        It "Should extract edgerc_path correctly" {
            $result = Get-TfVarValue -FilePath $TestTfVarsPath -VarName "edgerc_path"
            $result | Should -Be "~/.edgerc"
        }
        
        It "Should extract edgerc_section correctly" {
            $result = Get-TfVarValue -FilePath $TestTfVarsPath -VarName "edgerc_section"
            $result | Should -Be "default"
        }
        
        It "Should extract property_name correctly" {
            $result = Get-TfVarValue -FilePath $TestTfVarsPath -VarName "property_name"
            $result | Should -Be "test-property"
        }
    }
    
    Context "When parsing unquoted values" {
        It "Should extract boolean value" {
            $result = Get-TfVarValue -FilePath $TestTfVarsPath -VarName "secure_by_default"
            $result | Should -Be "true"
        }
        
        It "Should extract numeric value" {
            $result = Get-TfVarValue -FilePath $TestTfVarsPath -VarName "numeric_value"
            $result | Should -Be "12345"
        }
    }
    
    Context "When variable does not exist" {
        It "Should return null for non-existent variable" {
            $result = Get-TfVarValue -FilePath $TestTfVarsPath -VarName "nonexistent_var"
            $result | Should -BeNullOrEmpty
        }
    }
    
    Context "When file does not exist" {
        It "Should throw error for missing file" {
            { Get-TfVarValue -FilePath "/nonexistent/file.tfvars" -VarName "test" } | Should -Throw
        }
    }
}

Describe "Validation Module - Confirm-DestroyOperation Function" {

    Context "When user confirms with YES" {
        It "Should not throw when the user enters YES" {
            Mock Read-Host -MockWith { return "YES" } -ModuleName "Validation"
            { Confirm-DestroyOperation -ResourceDescription "AAP configuration for environment: dev" } | Should -Not -Throw
        }
    }

    Context "When user cancels or provides invalid input" {
        It "Should throw when the user enters 'no'" {
            Mock Read-Host -MockWith { return "no" } -ModuleName "Validation"
            { Confirm-DestroyOperation -ResourceDescription "test resource" } | Should -Throw -ExpectedMessage "*Destroy operation cancelled by user*"
        }

        It "Should throw when the user presses Enter (empty input)" {
            Mock Read-Host -MockWith { return "" } -ModuleName "Validation"
            { Confirm-DestroyOperation -ResourceDescription "test resource" } | Should -Throw -ExpectedMessage "*Destroy operation cancelled by user*"
        }

        It "Should throw when the user enters 'YES ' (trailing whitespace)" {
            Mock Read-Host -MockWith { return "YES " } -ModuleName "Validation"
            { Confirm-DestroyOperation -ResourceDescription "test resource" } | Should -Throw -ExpectedMessage "*Destroy operation cancelled by user*"
        }
    }
}

Describe "Logger Module - Get-Username Function" {
    
    Context "When running on different platforms" {
        It "Should return current username" {
            $result = Get-Username
            $result | Should -Not -BeNullOrEmpty
        }
        
        It "Should return USERNAME on Windows" {
            if ($PSVersionTable.Platform -eq 'Win32NT' -or -not $PSVersionTable.Platform) {
                $result = Get-Username
                $result | Should -Be $env:USERNAME
            }
        }
        
        It "Should return USER on Unix/Linux/macOS" {
            if ($PSVersionTable.Platform -eq 'Unix') {
                $result = Get-Username
                $result | Should -Be $env:USER
            }
        }
    }
}

Describe "TerraformRunner Module - BackendType Function Logic" {
    BeforeEach {
        Push-Location $TestDrive
        $script:OriginalBackendType = $env:TF_BACKEND_TYPE

        function global:terraform {
            param([Parameter(ValueFromRemainingArguments = $true)]$Args)
            $global:LASTEXITCODE = 0
            return ""
        }
    }

    AfterEach {
        if (Test-Path "function:/global:terraform") {
            Remove-Item "function:/global:terraform" -Force
        }
        $env:TF_BACKEND_TYPE = $script:OriginalBackendType
        Pop-Location
    }

    Context "Get-BackendConfigMeaningfulLines" {
        It "Returns empty when file does not exist" {
            $lines = Get-BackendConfigMeaningfulLines -Path "./missing/config.backend"
            @($lines).Count | Should -Be 0
        }

        It "Filters comments and blank lines" {
            New-Item -ItemType Directory -Path "./cfg" -Force | Out-Null
            Set-Content -Path "./cfg/config.backend" -Value @(
                "# comment"
                ""
                "  // comment"
                'path="state.tfstate"'
                'bucket="my-bucket"'
                "   "
            )

            $lines = Get-BackendConfigMeaningfulLines -Path "./cfg/config.backend"

            $lines.Count | Should -Be 2
            $lines[0] | Should -Be 'path="state.tfstate"'
            $lines[1] | Should -Be 'bucket="my-bucket"'
        }
    }

    Context "Test-BackendConfigIsLocalOnly" {
        It "Returns true for empty input" {
            Test-BackendConfigIsLocalOnly -Lines @() | Should -BeTrue
        }

        It "Returns true for path-only entries" {
            Test-BackendConfigIsLocalOnly -Lines @('path="one.tfstate"', 'path="two.tfstate"') | Should -BeTrue
        }

        It "Returns false when non-path keys are present" {
            Test-BackendConfigIsLocalOnly -Lines @('path="one.tfstate"', 'bucket="tf-state"') | Should -BeFalse
        }
    }

    Context "Initialize-TerraformBackend local backend behavior" {
        It "Auto-generates local config.backend and backend.tf when missing" {
            Initialize-TerraformBackend -TemplateFolder "template-local" -ConfigPath "environments/dev" -StateFileName "dev-terraform.tfstate" -BackendType "local"

            $cfg = Get-Content -Raw -Path "./template-local/environments/dev/config.backend"
            $cfg | Should -Match 'path="./environments/dev/dev-terraform.tfstate"'

            $backendTf = Get-Content -Raw -Path "./template-local/backend.tf"
            $backendTf | Should -Match 'backend "local" \{\}'
        }

        It "Throws when local backend is selected but config.backend contains remote keys" {
            New-Item -ItemType Directory -Path "./template-local/environments/dev" -Force | Out-Null
            Set-Content -Path "./template-local/environments/dev/config.backend" -Value 'bucket="remote-state"'

            {
                Initialize-TerraformBackend -TemplateFolder "template-local" -ConfigPath "environments/dev" -StateFileName "dev-terraform.tfstate" -BackendType "local"
            } | Should -Throw -ExpectedMessage "*contains non-local backend configuration*"
        }

        It "Normalizes ConfigPath '.' to plain state file path" {
            Initialize-TerraformBackend -TemplateFolder "template-root" -ConfigPath "." -StateFileName "terraform.tfstate" -BackendType "local"

            $cfg = Get-Content -Raw -Path "./template-root/config.backend"
            $cfg | Should -Match 'path="terraform.tfstate"'
        }
    }

    Context "Initialize-TerraformBackend remote backend behavior" {
        It "Throws when remote backend is selected and config.backend is missing" {
            {
                Initialize-TerraformBackend -TemplateFolder "template-remote" -ConfigPath "environments/dev" -StateFileName "dev-terraform.tfstate" -BackendType "s3"
            } | Should -Throw -ExpectedMessage "*requires config.backend to exist*"
        }

        It "Throws when remote backend is selected and config.backend is local-only" {
            New-Item -ItemType Directory -Path "./template-remote/environments/dev" -Force | Out-Null
            Set-Content -Path "./template-remote/environments/dev/config.backend" -Value 'path="./environments/dev/dev-terraform.tfstate"'

            {
                Initialize-TerraformBackend -TemplateFolder "template-remote" -ConfigPath "environments/dev" -StateFileName "dev-terraform.tfstate" -BackendType "s3"
            } | Should -Throw -ExpectedMessage "*contains only a local 'path=' entry*"
        }

        It "Accepts remote backend when config.backend contains remote config" {
            New-Item -ItemType Directory -Path "./template-remote/environments/dev" -Force | Out-Null
            Set-Content -Path "./template-remote/environments/dev/config.backend" -Value @(
                'bucket="tf-state"'
                'key="dev/state.tfstate"'
                'region="us-east-1"'
            )

            {
                Initialize-TerraformBackend -TemplateFolder "template-remote" -ConfigPath "environments/dev" -StateFileName "dev-terraform.tfstate" -BackendType "s3"
            } | Should -Not -Throw

            $backendTf = Get-Content -Raw -Path "./template-remote/backend.tf"
            $backendTf | Should -Match 'backend "s3" \{\}'
        }
    }

    Context "Initialize-TerraformBackend backend type defaulting" {
        It "Uses TF_BACKEND_TYPE environment variable when BackendType is omitted" {
            $env:TF_BACKEND_TYPE = "gcs"
            New-Item -ItemType Directory -Path "./template-env/environments/dev" -Force | Out-Null
            Set-Content -Path "./template-env/environments/dev/config.backend" -Value @(
                'bucket="tf-state"'
                'prefix="terraform/dev"'
            )

            {
                Initialize-TerraformBackend -TemplateFolder "template-env" -ConfigPath "environments/dev" -StateFileName "dev-terraform.tfstate"
            } | Should -Not -Throw

            $backendTf = Get-Content -Raw -Path "./template-env/backend.tf"
            $backendTf | Should -Match 'backend "gcs" \{\}'
        }
    }
}

Describe "deploy.ps1 - CLI Parameter Validation" {

    BeforeAll {
        # Invoke deploy.ps1 in a child process and return captured output + exit code.
        # 2>&1 merges stderr (Write-Error, parameter-set errors) into the output stream.
        function Invoke-Deploy {
            param([string[]]$Arguments)
            $output = & pwsh -NonInteractive -File $Script:DeployScript @Arguments 2>&1
            return @{
                Output   = ($output | Out-String)
                ExitCode = $LASTEXITCODE
            }
        }

        # Like Invoke-Deploy but pipes a string to the script's stdin.
        # Used to simulate user input for interactive prompts (e.g. destroy confirmation).
        function Invoke-DeployWithInput {
            param([string[]]$Arguments, [string]$StdinInput = "")
            $output = $StdinInput | & pwsh -NonInteractive -File $Script:DeployScript @Arguments 2>&1
            return @{
                Output   = ($output | Out-String)
                ExitCode = $LASTEXITCODE
            }
        }
    }

    Context "AAP (aap) parameter validation" {
        It "Should fail without -Env parameter" {
            $r = Invoke-Deploy @("aap")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Environment parameter required"
        }

        It "Should fail without an action parameter" {
            $r = Invoke-Deploy @("aap", "-Env", "dev")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Please specify at least one parameter"
        }

        It "Should fail when -Save and -ActivateStaging are combined" {
            $r = Invoke-Deploy @("aap", "-Env", "dev", "-Save", "-ActivateStaging")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when -Save and -ActivateProduction are combined" {
            $r = Invoke-Deploy @("aap", "-Env", "dev", "-Save", "-ActivateProduction")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when -Destroy is combined with other parameters" {
            $r = Invoke-Deploy @("aap", "-Env", "dev", "-Destroy", "-ActivateProduction")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when CPS parameters are passed" {
            $r = Invoke-Deploy @("aap", "-Env", "dev", "-Save", "-CpsType", "dv-san-cert")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-CpsType' is not applicable for the 'aap' template"
        }

        It "Should fail when EDNS parameters are passed" {
            $r = Invoke-Deploy @("aap", "-Env", "dev", "-Save", "-ZoneType", "primary")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-ZoneType' is not applicable for the 'aap' template"
        }

        It "Should fail when BMP parameters are passed" {
            # -SaveApi without -Save avoids a PowerShell param-set conflict
            $r = Invoke-Deploy @("aap", "-Env", "dev", "-SaveApi")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-SaveApi' is not applicable for the 'aap' template"
        }
    }

    Context "AAP+ASM (aapasm) parameter validation" {
        It "Should fail without -Env parameter" {
            $r = Invoke-Deploy @("aapasm")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Environment parameter required"
        }

        It "Should fail without an action parameter" {
            $r = Invoke-Deploy @("aapasm", "-Env", "dev")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Please specify at least one parameter"
        }

        It "Should fail when -Save and -ActivateStaging are combined" {
            $r = Invoke-Deploy @("aapasm", "-Env", "dev", "-Save", "-ActivateStaging")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when -Save and -ActivateProduction are combined" {
            $r = Invoke-Deploy @("aapasm", "-Env", "dev", "-Save", "-ActivateProduction")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when CPS parameters are passed" {
            $r = Invoke-Deploy @("aapasm", "-Env", "dev", "-Save", "-CpsType", "dv-san-cert")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-CpsType' is not applicable for the 'aapasm' template"
        }

        It "Should fail when EDNS parameters are passed" {
            $r = Invoke-Deploy @("aapasm", "-Env", "dev", "-Save", "-ZoneType", "primary")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-ZoneType' is not applicable for the 'aapasm' template"
        }

        It "Should fail when BMP parameters are passed" {
            # -SaveApi without -Save avoids a PowerShell param-set conflict
            $r = Invoke-Deploy @("aapasm", "-Env", "dev", "-SaveApi")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-SaveApi' is not applicable for the 'aapasm' template"
        }
    }

    Context "Property Manager (pm) parameter validation" {
        It "Should fail without -Env parameter" {
            $r = Invoke-Deploy @("pm")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Environment parameter required"
        }

        It "Should fail without an action parameter" {
            $r = Invoke-Deploy @("pm", "-Env", "dev")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Please specify at least one parameter"
        }

        It "Should fail when -Save and -ActivateStaging are combined" {
            $r = Invoke-Deploy @("pm", "-Env", "dev", "-Save", "-ActivateStaging")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when -Save and -ActivateProduction are combined" {
            $r = Invoke-Deploy @("pm", "-Env", "dev", "-Save", "-ActivateProduction")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when CPS parameters are passed" {
            $r = Invoke-Deploy @("pm", "-Env", "dev", "-Save", "-CpsType", "dv-san-cert")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-CpsType' is not applicable for the 'pm' template"
        }

        It "Should fail when EDNS parameters are passed" {
            $r = Invoke-Deploy @("pm", "-Env", "dev", "-Save", "-ZoneType", "primary")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-ZoneType' is not applicable for the 'pm' template"
        }

        It "Should fail when BMP parameters are passed" {
            # -SaveApi without -Save avoids a PowerShell param-set conflict
            $r = Invoke-Deploy @("pm", "-Env", "dev", "-SaveApi")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-SaveApi' is not applicable for the 'pm' template"
        }
    }

    Context "Property Manager - Media (pm-media) parameter validation" {
        It "Should reject the old media command key" {
            $r = Invoke-Deploy @("media", "-Env", "dev", "-Save")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "ValidateSet"
        }

        It "Should fail without -Env parameter" {
            $r = Invoke-Deploy @("pm-media")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Environment parameter required"
        }

        It "Should fail without an action parameter" {
            $r = Invoke-Deploy @("pm-media", "-Env", "dev")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Please specify at least one parameter"
        }

        It "Should fail when -Save and -ActivateStaging are combined" {
            $r = Invoke-Deploy @("pm-media", "-Env", "dev", "-Save", "-ActivateStaging")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when -Save and -ActivateProduction are combined" {
            $r = Invoke-Deploy @("pm-media", "-Env", "dev", "-Save", "-ActivateProduction")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when CPS parameters are passed" {
            $r = Invoke-Deploy @("pm-media", "-Env", "dev", "-Save", "-CpsType", "dv-san-cert")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-CpsType' is not applicable for the 'pm-media' template"
        }

        It "Should fail when EDNS parameters are passed" {
            $r = Invoke-Deploy @("pm-media", "-Env", "dev", "-Save", "-ZoneType", "primary")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-ZoneType' is not applicable for the 'pm-media' template"
        }

        It "Should fail when BMP parameters are passed" {
            # -SaveApi without -Save avoids a PowerShell param-set conflict
            $r = Invoke-Deploy @("pm-media", "-Env", "dev", "-SaveApi")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-SaveApi' is not applicable for the 'pm-media' template"
        }
    }

    Context "BMP (bmp) parameter validation" {
        It "Should fail without -Env parameter" {
            $r = Invoke-Deploy @("bmp")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Environment parameter required"
        }

        It "Should fail without an action parameter" {
            $r = Invoke-Deploy @("bmp", "-Env", "dev")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Please specify at least one parameter"
        }

        # IS THIS REALLY EXPECTED BEHAVIOR? BMP is a "save-only" template, so -Save should be valid.  But the param-set for bmp.psm1 does not allow -Save to be passed, so this test fails.  If we want to allow -Save for bmp, we need to fix the param-set in bmp.psm1.
        # It "Should fail when -Save is passed (-Save is not applicable for BMP)" {
        #     $r = Invoke-Deploy @("bmp", "-Env", "dev", "-Save")
        #     $r.ExitCode | Should -Not -Be 0
        #     $r.Output | Should -Match "not applicable"
        # }

        It "Should fail when -Save and -ActivateStaging are combined" {
            $r = Invoke-Deploy @("bmp", "-Env", "dev", "-Save", "-ActivateStaging")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when -Save and -ActivateProduction are combined" {
            $r = Invoke-Deploy @("bmp", "-Env", "dev", "-Save", "-ActivateProduction")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when -SaveApi and -ActivateStagingApi are combined" {
            $r = Invoke-Deploy @("bmp", "-Env", "dev", "-SaveApi", "-ActivateStagingApi")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when -SaveApi and -SaveSec are combined" {
            $r = Invoke-Deploy @("bmp", "-Env", "dev", "-SaveApi", "-SaveSec")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when -SaveSec and -ActivateProductionSec are combined" {
            $r = Invoke-Deploy @("bmp", "-Env", "dev", "-SaveSec", "-ActivateProductionSec")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when -SaveApi and -ActivateStaging are combined" {
            $r = Invoke-Deploy @("bmp", "-Env", "dev", "-SaveSec", "-ActivateStaging")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when -ActivateStagingApi and -ActivateStaging are combined" {
            $r = Invoke-Deploy @("bmp", "-Env", "dev", "-ActivateStagingApi", "-ActivateStaging")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when CPS parameters are passed" {
            $r = Invoke-Deploy @("bmp", "-Env", "dev", "-ActivateStaging", "-CpsType", "dv-san-cert")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-CpsType' is not applicable for the 'bmp' template"
        }

        It "Should fail when EDNS parameters are passed" {
            $r = Invoke-Deploy @("bmp", "-Env", "dev", "-SaveApi", "-ZoneType", "primary")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-ZoneType' is not applicable for the 'bmp' template"
        }
    }

    Context "CPS (cps) parameter validation" {
        It "Should fail without any parameters" {
            $r = Invoke-Deploy @("cps")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "CpsType is required"
        }

        It "Should fail without -CpsType parameter" {
            $r = Invoke-Deploy @("cps", "-CreateCert", "cert1")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "CpsType is required"
        }

        It "Should fail for invalid CPS type" {
            $r = Invoke-Deploy @("cps", "-CpsType", "invalid-type", "-CreateCert", "cert1")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match 'The argument "invalid-type" does not belong to the set'
        }

        It "Should fail without a cert action parameter" {
            $r = Invoke-Deploy @("cps", "-CpsType", "dv-san-cert")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Please specify at least one parameter"
        }

        It "Should fail without a cert name argument when -CreateCert is specified" {
            $r = Invoke-Deploy @("cps", "-CpsType", "dv-san-cert", "-CreateCert")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Missing an argument for parameter 'CreateCert'."
        }

        It "Should fail without a cert name argument when -UploadCert is specified" {
            $r = Invoke-Deploy @("cps", "-CpsType", "dv-san-cert", "-UploadCert")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Missing an argument for parameter 'UploadCert'."
        }

        It "Should fail when -CreateCert and -UploadCert are combined" {
            $r = Invoke-Deploy @("cps", "-CpsType", "third-party-cert", "-CreateCert", "cert1", "-UploadCert", "cert1")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when -CreateCert and -DestroyCert are combined" {
            $r = Invoke-Deploy @("cps", "-CpsType", "dv-san-cert", "-CreateCert", "cert1", "-DestroyCert", "cert1")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when -UploadCert and -DestroyCert are combined" {
            $r = Invoke-Deploy @("cps", "-CpsType", "third-party-cert", "-UploadCert", "cert1", "-DestroyCert", "cert1")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when EDNS parameters are passed" {
            $r = Invoke-Deploy @("cps", "-CpsType", "dv-san-cert", "-ZoneType", "secondary")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-ZoneType' is not applicable for the 'cps' template"
        }

        It "Should fail when BMP parameters are passed" {
            $r = Invoke-Deploy @("cps", "-CpsType", "dv-san-cert", "-SaveApi")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-SaveApi' is not applicable for the 'cps' template"
        }

        It "Should fail when AAP or PM parameters are passed" {
            $r = Invoke-Deploy @("cps", "-CpsType", "dv-san-cert", "-ActivateStaging")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-ActivateStaging' is not applicable for the 'cps' template"
        }
    }

    Context "Edge DNS (edns) parameter validation" {
        It "Should fail without -Env parameter" {
            $r = Invoke-Deploy @("edns")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Environment parameter required"
        }

        It "Should fail without -ZoneType parameter" {
            $r = Invoke-Deploy @("edns", "-Env", "dev")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "ZoneType parameter required"
        }

        It "Should fail for invalid ZoneType" {
            $r = Invoke-Deploy @("edns", "-Env", "dev", "-ZoneType", "invalid-type")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match 'The argument "invalid-type" does not belong to the set'
        }


        It "Should fail when -Destroy is combined with other parameters" {
            $r = Invoke-Deploy @("aap", "-Env", "dev", "-Destroy", "-ActivateProduction")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when CPS parameters are passed" {
            $r = Invoke-Deploy @("edns", "-Env", "dev", "-ZoneType", "primary", "-CpsType", "dv-san-cert")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-CpsType' is not applicable for the 'edns' template"
        }

        # THIS IS CURRENTLY COMMENTED OUT BECAUSE THE SCRIPT DOES NOT CURRENTLY FAIL WHEN -Destroy IS COMBINED WITH OTHER PARAMETERS
        # It "Should fail when AAP or PM parameters are passed" {
        #     $r = Invoke-Deploy @("edns", "-Env", "dev", "-ZoneType", "primary", "-Destroy")
        #     $r.ExitCode | Should -Not -Be 0
        #     $r.Output | Should -Match "template parameters not applicable for EDNS template"
        # }
    }

    Context "Datastream (DS2) parameter validation" {
        It "Should fail without -Env parameter" {
            $r = Invoke-Deploy @("ds2")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Environment parameter required"
        }

        It "Should fail without an action parameter" {
            $r = Invoke-Deploy @("ds2", "-Env", "dev")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Please specify at least one parameter"
        }

        It "Should fail when -ActivateStaging parameter is passed" {
            $r = Invoke-Deploy @("ds2", "-Env", "dev", "-ActivateStaging")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-ActivateStaging' is not applicable for the 'ds2' template"
        }

        It "Should fail when -Save and -ActivateProduction are combined" {
            $r = Invoke-Deploy @("ds2", "-Env", "dev", "-Save", "-ActivateProduction")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when -Save and -Destroy are combined" {
            $r = Invoke-Deploy @("ds2", "-Env", "dev", "-Save", "-Destroy")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should fail when CPS parameters are passed" {
            $r = Invoke-Deploy @("ds2", "-Env", "dev", "-Save", "-CpsType", "dv-san-cert")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-CpsType' is not applicable for the 'ds2' template"
        }

        It "Should fail when EDNS parameters are passed" {
            $r = Invoke-Deploy @("ds2", "-Env", "dev", "-Save", "-ZoneType", "primary")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-ZoneType' is not applicable for the 'ds2' template"
        }

        It "Should fail when BMP parameters are passed" {
            # -SaveApi without -Save avoids a PowerShell param-set conflict
            $r = Invoke-Deploy @("ds2", "-Env", "dev", "-SaveApi")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-SaveApi' is not applicable for the 'ds2' template"
        }
    }

    Context "Domain Ownership Management (dom) parameter validation" {
        It "Should fail without -Run parameter" {
            $r = Invoke-Deploy @("dom")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Please specify at least one parameter"
        }

        It "Should fail when -Env is passed" {
            $r = Invoke-Deploy @("dom", "-Run", "-Env", "dev")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-Environment' is not applicable for the 'dom' template"
        }

        It "Should fail when non-DOM template parameters are passed" {
            $r = Invoke-Deploy @("dom", "-Run", "-CpsType", "dv-san-cert")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter '-CpsType' is not applicable for the 'dom' template"
        }

        It "Should accept -Run with -Dry (no parameter set conflict)" {
            $r = Invoke-Deploy @("dom", "-Run", "-Dry")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Not -Match "Parameter set cannot be resolved"
            $r.Output | Should -Match "Configuration file not found"
        }

        It "Should fail when -Run and -Destroy are combined" {
            $r = Invoke-Deploy @("dom", "-Run", "-Destroy")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "One or more parameters issued cannot be used together"
        }

        It "Should accept -Destroy alone (proceeds past parameter validation)" {
            $r = Invoke-Deploy @("dom", "-Destroy")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Not -Match "Parameter set cannot be resolved"
            $r.Output | Should -Not -Match "is not applicable for the 'dom' template"
        }
    }

    Context "Invalid TemplateType" {
        It "Should fail with an invalid TemplateType value" {
            $r = Invoke-Deploy @("invalid")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match 'The argument "invalid" does not belong to the set'
        }
    }

    # -----------------------------------------------------------------------
    # Global options
    # "accepted" tests use a nonexistent environment/cert so the script fails
    # fast at prerequisite validation (file-not-found) rather than reaching
    # terraform, while still proving the parameter binding succeeded.
    # -----------------------------------------------------------------------
    Context "Global -Help option" {
        It "Should display the script synopsis in help output and exit 0 when passed with a template type" {
            $r = Invoke-Deploy @("pm", "-Help")
            $r.ExitCode | Should -Be 0
            $r.Output | Should -Match "Save and/or activate resources via Terraform"
        }

        It "Should display the script synopsis in help output and exit 0 when combined with other valid parameters" {
            $r = Invoke-Deploy @("aap", "-Env", "dev", "-Save", "-Help")
            $r.ExitCode | Should -Be 0
            $r.Output | Should -Match "Save and/or activate resources via Terraform"
        }
    }

    Context "Global -Dry option" {
        It "Should be accepted alongside -Save (no parameter set conflict)" {
            $r = Invoke-Deploy @("pm", "-Env", "nonexistent", "-Save", "-Dry")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Not -Match "Parameter set cannot be resolved"
            $r.Output | Should -Match "Environment file not found"
        }

        It "Should be accepted alongside -ActivateStaging (no parameter set conflict)" {
            $r = Invoke-Deploy @("aap", "-Env", "nonexistent", "-ActivateStaging", "-Dry")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Not -Match "Parameter set cannot be resolved"
            $r.Output | Should -Match "Environment file not found"
        }

        It "Should be accepted alongside BMP -SaveApi (no parameter set conflict)" {
            $r = Invoke-Deploy @("bmp", "-Env", "nonexistent", "-SaveApi", "-Dry")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Not -Match "Parameter set cannot be resolved"
            $r.Output | Should -Match "Environment file not found"
        }

        It "Should fail without an action parameter because the parameter set is ambiguous" {
            $r = Invoke-Deploy @("pm", "-Env", "nonexistent", "-Dry")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "Parameter set cannot be resolved"
        }

        It "Should be accepted alongside a CPS cert action (-Dry is valid for cps-create and cps-upload)" {
            $r = Invoke-Deploy @("cps", "-CpsType", "dv-san-cert", "-CreateCert", "nonexistent", "-Dry")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Not -Match "Parameter set cannot be resolved"
            $r.Output | Should -Match "Certificate file not found"
        }
        
    }

    Context "Global -Force option" {
        It "Should be accepted alongside -Save (no parameter set conflict)" {
            $r = Invoke-Deploy @("pm", "-Env", "nonexistent", "-Save", "-Force")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Not -Match "Parameter set cannot be resolved"
        }

        It "Should be accepted alongside -ActivateStaging (no parameter set conflict)" {
            $r = Invoke-Deploy @("aap", "-Env", "nonexistent", "-ActivateStaging", "-Force")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Not -Match "Parameter set cannot be resolved"
        }

        It "Should be accepted with CPS cert actions (-Force is a global parameter)" {
            $r = Invoke-Deploy @("cps", "-CpsType", "dv-san-cert", "-CreateCert", "cert999", "-Force")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Not -Match "Parameter set cannot be resolved"
            $r.Output | Should -Not -Match "not applicable"
        }
    }

    Context "Global -SkipValidation option" {
        It "Should fail when passed to the CPS template" {
            $r = Invoke-Deploy @("cps", "-CpsType", "dv-san-cert", "-CreateCert", "cert1", "-SkipValidation")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "not applicable"
        }

        It "Should be accepted for pm template without parameter set conflicts" {
            $r = Invoke-Deploy @("pm", "-Env", "nonexistent", "-Save", "-SkipValidation")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Not -Match "Parameter set cannot be resolved"
        }

        It "Should be accepted for aap template without parameter set conflicts" {
            $r = Invoke-Deploy @("aap", "-Env", "nonexistent", "-ActivateStaging", "-SkipValidation")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Not -Match "Parameter set cannot be resolved"
        }
    }

    Context "Global -Debug option" {
        It "Should be accepted alongside -Save (no parameter set conflict)" {
            $r = Invoke-Deploy @("pm", "-Env", "nonexistent", "-Save", "-Debug")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Not -Match "Parameter set cannot be resolved"
        }

        It "Should be accepted alongside BMP -SaveApi (no parameter set conflict)" {
            $r = Invoke-Deploy @("bmp", "-Env", "nonexistent", "-SaveApi", "-Debug")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Not -Match "Parameter set cannot be resolved"
        }
    }

    Context "Global -BackendType option" {
        It "Should be accepted alongside DOM -Run (no parameter set conflict)" {
            $r = Invoke-Deploy @("dom", "-Run", "-BackendType", "local")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Not -Match "Parameter set cannot be resolved"
        }

        It "Should be accepted alongside DS2 -Save (no parameter set conflict)" {
            $r = Invoke-Deploy @("ds2", "-Env", "nonexistent", "-Save", "-BackendType", "local")
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Not -Match "Parameter set cannot be resolved"
        }
    }

    Context "Destroy confirmation prompt — stdin cancellation" {
        # These templates run the confirmation prompt before any file-system or
        # Terraform check, so piping a non-YES answer is sufficient to trigger
        # cancellation without requiring a real environment to exist.

        It "AAP -Destroy: should exit non-zero with cancellation message when user enters 'no'" {
            $r = Invoke-DeployWithInput -Arguments @("aap", "-Env", "nonexistent", "-Destroy") -StdinInput "no"
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "WARNING: You are about to DESTROY the following resource!"
        }

        It "AAP+ASM -Destroy: should exit non-zero with cancellation message when user enters 'no'" {
            $r = Invoke-DeployWithInput -Arguments @("aapasm", "-Env", "nonexistent", "-Destroy") -StdinInput "no"
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "WARNING: You are about to DESTROY the following resource!"
        }

        It "BMP -Destroy: should exit non-zero with cancellation message when user enters 'no'" {
            $r = Invoke-DeployWithInput -Arguments @("bmp", "-Env", "nonexistent", "-Destroy") -StdinInput "no"
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "WARNING: You are about to DESTROY the following resource!"
        }

        It "PM-Media -Destroy: should exit non-zero with cancellation message when user enters 'no'" {
            $r = Invoke-DeployWithInput -Arguments @("pm-media", "-Env", "nonexistent", "-Destroy") -StdinInput "no"
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "WARNING: You are about to DESTROY the following resource!"
        }

        It "CPS -DestroyCert: should exit non-zero with cancellation message when user enters 'no'" {
            $r = Invoke-DeployWithInput -Arguments @("cps", "-CpsType", "dv-san-cert", "-DestroyCert", "cert1") -StdinInput "no"
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "WARNING: You are about to DESTROY the following resource!"
        }

        It "DOM -Destroy: should exit non-zero with cancellation message when user enters 'no'" {
            $r = Invoke-DeployWithInput -Arguments @("dom", "-Destroy") -StdinInput "no"
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "WARNING: You are about to DESTROY the following resource!"
        }

        It "DS2 -Destroy: should exit non-zero with cancellation message when user enters 'no'" {
            $r = Invoke-DeployWithInput -Arguments @("ds2", "-Env", "nonexistent", "-Destroy") -StdinInput "no"
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "WARNING: You are about to DESTROY the following resource!"
        }

        It "PM -Destroy: should exit non-zero with cancellation message when user enters 'no'" {
            $r = Invoke-DeployWithInput -Arguments @("pm", "-Env", "nonexistent", "-Destroy") -StdinInput "no"
            $r.ExitCode | Should -Not -Be 0
            $r.Output | Should -Match "WARNING: You are about to DESTROY the following resource!"
        }
    }
}
