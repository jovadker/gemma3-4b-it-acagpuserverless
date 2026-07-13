# Stop execution on any error
$ErrorActionPreference = "Stop"

#az login --tenant 9b7dd4f7-a403-4500-afad-77b33b78b1d8 --scope "https://management.core.windows.net//.default"

$ContainerAppName = "gemma-3-4b-gpu"
$acrName = "jvllmcontainersregistry"
$acrLoginServer = "$acrName.azurecr.io"
$ContainerImageName = "gemma-3-4b-gpu:latest"
$ContainerImageFullName = "$acrLoginServer/$ContainerImageName"

# Deploy infrastructure using Bicep
Write-Host "Deploying infrastructure..." -ForegroundColor Cyan

$rg= "ACA.GPU.LLM.RG"

az group create --name $rg --location italynorth

$errFile = [System.IO.Path]::GetTempFileName()
az deployment group create `
    --resource-group $rg `
    --name main `
    --template-file .\infra\main.bicep `
    --parameters .\infra\main.parameters.json containerAppName=$ContainerAppName containerImageName=$ContainerImageFullName `
    2>$errFile
if ($LASTEXITCODE -ne 0) {
    Write-Host "--- Deployment error (stderr) ---" -ForegroundColor Red
    Get-Content $errFile | Write-Host -ForegroundColor Red
    Remove-Item $errFile -ErrorAction SilentlyContinue
    Write-Host "--- ARM operation errors ---" -ForegroundColor Red
    az deployment operation group list --resource-group $rg --name main `
        --query "[?properties.provisioningState=='Failed'].{resource:properties.targetResource.resourceName, error:properties.statusMessage.error}" `
        --output table
    throw "Infrastructure deployment failed"
}
Remove-Item $errFile -ErrorAction SilentlyContinue

Write-Host "Logging into ACR..." -ForegroundColor Cyan
az acr login --name $acrName
if ($LASTEXITCODE -ne 0) { throw "ACR login failed" }

Write-Host "Building Docker image..." -ForegroundColor Cyan
$buildTime = Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ"

# Check if HF_TOKEN environment variable is set
$hfToken = $env:HF_TOKEN
if (-not $hfToken) {
    Write-Host "WARNING: HF_TOKEN environment variable not set. Model download may fail for gated models." -ForegroundColor Yellow
    Write-Host "Set your HuggingFace token: `$env:HF_TOKEN = 'your_token_here'" -ForegroundColor Yellow
}

az acr build --registry $acrName --resource-group $rg --image $ContainerImageName --build-arg "BUILD_TIME=$buildTime" --build-arg "HF_TOKEN=$hfToken" .
if ($LASTEXITCODE -ne 0) { throw "Docker build failed" }

# Update container app with actual image and managed identity registry auth
Write-Host "Updating container app with actual image..." -ForegroundColor Cyan
az containerapp registry set --name $ContainerAppName `
    --resource-group $rg `
    --server $acrLoginServer `
    --identity system
if ($LASTEXITCODE -ne 0) { throw "Registry identity config failed" }

az containerapp update --name $ContainerAppName `
    --resource-group $rg `
    --image $ContainerImageFullName `
    --set-env-vars NVIDIA_DRIVER_CAPABILITIES=compute,utility VLLM_GPU_MEMORY_UTILIZATION=0.70 VLLM_ENFORCE_EAGER=true
if ($LASTEXITCODE -ne 0) { throw "Container app update failed" }

az containerapp update --name $ContainerAppName `
    --resource-group $rg `
    --min-replicas 1 --max-replicas 1
if ($LASTEXITCODE -ne 0) { throw "Scale config failed" }

Write-Host "Deployment completed successfully!" -ForegroundColor Green
