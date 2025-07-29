<#
.SYNOPSIS
    WampServer HTTPS Disabler Script (PowerShell Version)
.DESCRIPTION
    This script disables HTTPS on a local WampServer installation by:
    1. Restoring original Apache configuration from backups
    2. Removing SSL-specific settings
    3. Removing SSL virtual hosts
.NOTES
    Author: GitHub Copilot
    Requires: PowerShell 5.1+, Administrator privileges
#>

# Ensure script is run as Administrator
if (-not ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "Error: This script must be run as Administrator." -ForegroundColor Red
    Write-Host "Please right-click the script file and select 'Run with PowerShell as administrator'." -ForegroundColor Red
    Read-Host "Press Enter to exit"
    exit
}

Clear-Host
Write-Host "=================================================================" -ForegroundColor Cyan
Write-Host "WampServer HTTPS Disabler Script (PowerShell Version)" -ForegroundColor Cyan
Write-Host "This script will disable HTTPS on your local WampServer."
Write-Host "It will restore original Apache configuration files from backups."
Write-Host "=================================================================" -ForegroundColor Cyan
Write-Host ""

# --- 1. Get WampServer Installation Path ---
Write-Host "Please provide the full path to your WampServer installation directory." -ForegroundColor Yellow
Write-Host "Example: C:\wamp64"
Write-Host "If you press Enter without typing, 'C:\wamp64' will be used as the default."
Write-Host ""

$wampPathDefault = "C:\wamp64"
$wampPath = Read-Host "Enter your WampServer installation path (default: $wampPathDefault)"
if ([string]::IsNullOrWhiteSpace($wampPath)) { $wampPath = $wampPathDefault }

# Validate WAMP path
if (-not (Test-Path "$wampPath\wampmanager.exe")) {
    Write-Host "Error: WampServer not found at '$wampPath'." -ForegroundColor Red
    Write-Host "Make sure you enter the root directory where 'wampmanager.exe' is located." -ForegroundColor Red
    Read-Host "Press Enter to exit"
    exit
}
Write-Host "WampServer path confirmed: $wampPath" -ForegroundColor Green
Read-Host "Press Enter to continue"

# --- 2. Find Apache Version ---
$apacheVersions = Get-ChildItem -Path "$wampPath\bin\apache" -Directory -Filter "apache2.*"
if ($apacheVersions.Count -eq 0) {
    Write-Host "Error: Could not find Apache installation in '$wampPath\bin\apache'." -ForegroundColor Red
    Read-Host "Press Enter to exit"
    exit
}
$apacheVersion = $apacheVersions[0].Name
Write-Host "Found Apache version: $apacheVersion" -ForegroundColor Green
Read-Host "Press Enter to continue"

# Set up paths
$apacheConfDir = "$wampPath\bin\apache\$apacheVersion\conf"
$certDir = "$apacheConfDir\ssl"
$httpdConfFile = "$apacheConfDir\httpd.conf"
$httpdSslConfFile = "$apacheConfDir\extra\httpd-ssl.conf"
$vhostConfFile = "$apacheConfDir\extra\httpd-vhosts.conf"

# --- 3. Restoring Apache (httpd.conf) ---
Write-Host ""
Write-Host "--- 3. Restoring Apache (httpd.conf) ---" -ForegroundColor Cyan
Write-Host "Checking for backup of $httpdConfFile and restoring if available."
Write-Host ""

$confirm = Read-Host "Press Enter to RESTORE HTTPD.CONF or 'N' to skip this step"
if ($confirm -ne "N" -and $confirm -ne "n") {
    if (Test-Path "$httpdConfFile.bak") {
        try {
            Copy-Item -Path "$httpdConfFile.bak" -Destination $httpdConfFile -Force
            Write-Host "Successfully restored httpd.conf from backup." -ForegroundColor Green
        } catch {
            Write-Host "Error: Failed to restore httpd.conf: $_" -ForegroundColor Red
            
            # Fallback: Manually disable SSL if backup restore fails
            try {
                $httpdContent = Get-Content -Path $httpdConfFile -Raw
                $httpdContent = $httpdContent -replace 'LoadModule ssl_module modules/mod_ssl.so', '#LoadModule ssl_module modules/mod_ssl.so'
                $httpdContent = $httpdContent -replace 'Include conf/extra/httpd-ssl.conf', '#Include conf/extra/httpd-ssl.conf'
                $httpdContent | Set-Content -Path $httpdConfFile
                Write-Host "Manually disabled SSL module and SSL configuration in httpd.conf" -ForegroundColor Yellow
            } catch {
                Write-Host "Error: Failed to manually modify httpd.conf: $_" -ForegroundColor Red
            }
        }
    } else {
        Write-Host "Warning: No backup of httpd.conf found at $httpdConfFile.bak" -ForegroundColor Yellow
        Write-Host "Attempting to manually disable SSL..."
        
        try {
            $httpdContent = Get-Content -Path $httpdConfFile -Raw
            $httpdContent = $httpdContent -replace 'LoadModule ssl_module modules/mod_ssl.so', '#LoadModule ssl_module modules/mod_ssl.so'
            $httpdContent = $httpdContent -replace 'Include conf/extra/httpd-ssl.conf', '#Include conf/extra/httpd-ssl.conf'
            $httpdContent | Set-Content -Path $httpdConfFile
            Write-Host "Manually disabled SSL module and SSL configuration in httpd.conf" -ForegroundColor Yellow
        } catch {
            Write-Host "Error: Failed to manually modify httpd.conf: $_" -ForegroundColor Red
        }
    }
    Read-Host "Press Enter to continue"
}

# --- 4. Restoring Apache (httpd-ssl.conf) ---
Write-Host ""
Write-Host "--- 4. Restoring Apache (httpd-ssl.conf) ---" -ForegroundColor Cyan
Write-Host "Checking for backup of $httpdSslConfFile and restoring if available."
Write-Host ""

$confirm = Read-Host "Press Enter to RESTORE HTTPD-SSL.CONF or 'N' to skip this step"
if ($confirm -ne "N" -and $confirm -ne "n") {
    if (Test-Path "$httpdSslConfFile.bak") {
        try {
            Copy-Item -Path "$httpdSslConfFile.bak" -Destination $httpdSslConfFile -Force
            Write-Host "Successfully restored httpd-ssl.conf from backup." -ForegroundColor Green
        } catch {
            Write-Host "Error: Failed to restore httpd-ssl.conf: $_" -ForegroundColor Red
        }
    } else {
        Write-Host "Warning: No backup of httpd-ssl.conf found at $httpdSslConfFile.bak" -ForegroundColor Yellow
        Write-Host "The SSL configuration might remain active, but since SSL module is disabled in httpd.conf, it won't be used."
    }
    Read-Host "Press Enter to continue"
}

# --- 5. Restoring Virtual Hosts Configuration ---
Write-Host ""
Write-Host "--- 5. Restoring Virtual Hosts Configuration ---" -ForegroundColor Cyan
Write-Host "Checking for backup of $vhostConfFile and restoring if available."
Write-Host ""

$confirm = Read-Host "Press Enter to RESTORE VIRTUAL HOSTS or 'N' to skip this step"
if ($confirm -ne "N" -and $confirm -ne "n") {
    if (Test-Path "$vhostConfFile.bak") {
        try {
            Copy-Item -Path "$vhostConfFile.bak" -Destination $vhostConfFile -Force
            Write-Host "Successfully restored httpd-vhosts.conf from backup." -ForegroundColor Green
        } catch {
            Write-Host "Error: Failed to restore httpd-vhosts.conf: $_" -ForegroundColor Red
            
            # Fallback: Try to manually remove SSL virtual hosts if backup restore fails
            try {
                $vhostContent = Get-Content -Path $vhostConfFile -Raw
                $sslVhostPattern = '(?s)<VirtualHost\s+\*:443[^>]*>.*?</VirtualHost>'
                $vhostContent = [regex]::Replace($vhostContent, $sslVhostPattern, '')
                $vhostContent | Set-Content -Path $vhostConfFile
                Write-Host "Manually removed SSL VirtualHost entries from httpd-vhosts.conf" -ForegroundColor Yellow
            } catch {
                Write-Host "Error: Failed to manually modify httpd-vhosts.conf: $_" -ForegroundColor Red
            }
        }
    } else {
        Write-Host "Warning: No backup of httpd-vhosts.conf found at $vhostConfFile.bak" -ForegroundColor Yellow
        Write-Host "Attempting to manually remove SSL virtual hosts..."
        
        try {
            $vhostContent = Get-Content -Path $vhostConfFile -Raw
            $sslVhostPattern = '(?s)<VirtualHost\s+\*:443[^>]*>.*?</VirtualHost>'
            $vhostContent = [regex]::Replace($vhostContent, $sslVhostPattern, '')
            $vhostContent | Set-Content -Path $vhostConfFile
            Write-Host "Manually removed SSL VirtualHost entries from httpd-vhosts.conf" -ForegroundColor Yellow
        } catch {
            Write-Host "Error: Failed to manually modify httpd-vhosts.conf: $_" -ForegroundColor Red
        }
    }
    Read-Host "Press Enter to continue"
}

# --- 6. Clean Up SSL Certificate Files (Optional) ---
Write-Host ""
Write-Host "--- 6. Clean Up SSL Certificate Files (Optional) ---" -ForegroundColor Cyan
Write-Host "This will remove the SSL certificate directory and all certificates."
Write-Host "Note: This step is optional and safe to skip."
Write-Host ""

$confirm = Read-Host "Press Enter to REMOVE SSL CERTIFICATE FILES or 'N' to skip this step"
if ($confirm -ne "N" -and $confirm -ne "n") {
    if (Test-Path $certDir) {
        try {
            Remove-Item -Path $certDir -Recurse -Force
            Write-Host "Successfully removed SSL certificate directory: $certDir" -ForegroundColor Green
        } catch {
            Write-Host "Error: Failed to remove SSL certificate directory: $_" -ForegroundColor Red
            Write-Host "You may need to manually delete it later." -ForegroundColor Yellow
        }
    } else {
        Write-Host "SSL certificate directory not found at $certDir" -ForegroundColor Yellow
    }
    Read-Host "Press Enter to continue"
}

# --- Complete ---
Write-Host ""
Write-Host "=================================================================" -ForegroundColor Green
Write-Host "Disable Configuration Complete!" -ForegroundColor Green
Write-Host "=================================================================" -ForegroundColor Green
Write-Host ""
Write-Host "--- IMPORTANT NEXT STEPS ---" -ForegroundColor Yellow
Write-Host "1. RESTART WAMP SERVER:" -ForegroundColor White
Write-Host "   For the changes to take effect, you MUST restart your WampServer services."
Write-Host "   - Right-click the WampServer icon in the system tray (usually green)."
Write-Host "   - Go to 'Apache' -> 'Service administration'."
Write-Host "   - Click 'Restart Service' (or 'Stop Service' then 'Start Service')."
Write-Host "   - The WampServer icon should turn green again, indicating all services are running."
Write-Host ""
Write-Host "2. VERIFY HTTPS IS DISABLED:" -ForegroundColor White
Write-Host "   - Open your web browser and try to access https://localhost/"
Write-Host "   - The connection should fail, indicating that HTTPS is disabled."
Write-Host "   - Your HTTP site should still work normally at http://localhost/"
Write-Host ""
Write-Host "3. (OPTIONAL) REMOVE TRUSTED CERTIFICATE:" -ForegroundColor White
Write-Host "   If you previously added the self-signed certificate to your trusted certificates,"
Write-Host "   you may want to remove it:"
Write-Host "   - For Windows: Open 'Manage computer certificates' from Start menu"
Write-Host "   - Navigate to 'Trusted Root Certification Authorities' -> 'Certificates'"
Write-Host "   - Find and delete any certificates related to your localhost development"
Write-Host ""
Write-Host "Script finished." -ForegroundColor Cyan
Read-Host "Press Enter to exit"
