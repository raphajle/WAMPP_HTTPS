<#
.SYNOPSIS
    WampServer HTTPS Enabler Script (PowerShell Version)
.DESCRIPTION
    This script enables HTTPS on a local WampServer installation by:
    1. Generating a self-signed SSL certificate
    2. Configuring Apache to use SSL
    3. Setting up virtual hosts with HTTPS support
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
Write-Host "WampServer HTTPS Enabler Script (PowerShell Version)" -ForegroundColor Cyan
Write-Host "This script will help you enable HTTPS on your local WampServer."
Write-Host "It will generate a self-signed SSL certificate and configure Apache."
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
$apacheBinDir = "$wampPath\bin\apache\$apacheVersion\bin"
$certDir = "$apacheConfDir\ssl"
$wwwDir = "$wampPath\www"

# Create SSL certificate directory if it doesn't exist
if (-not (Test-Path $certDir)) {
    Write-Host "Creating SSL certificate directory: $certDir"
    try {
        New-Item -Path $certDir -ItemType Directory -Force | Out-Null
    } catch {
        Write-Host "Error: Failed to create SSL certificate directory. Check permissions." -ForegroundColor Red
        Read-Host "Press Enter to exit"
        exit
    }
}

# --- 3. Generating Self-Signed SSL Certificate ---
Write-Host ""
Write-Host "--- 3. Generating Self-Signed SSL Certificate ---" -ForegroundColor Cyan
Write-Host "This will create a private key and a self-signed certificate for 'localhost'."
Write-Host "You will NOT be prompted for details, as default values are used for automation."
Write-Host ""

$confirm = Read-Host "Press Enter to GENERATE SSL CERTIFICATE or 'N' to skip this step"
if ($confirm -ne "N" -and $confirm -ne "n") {
    # Check for openssl.exe
    if (-not (Test-Path "$apacheBinDir\openssl.exe")) {
        Write-Host "Error: openssl.exe not found at '$apacheBinDir\openssl.exe'." -ForegroundColor Red
        Write-Host "Please ensure OpenSSL is installed or available in your WampServer Apache bin directory." -ForegroundColor Red
        Read-Host "Press Enter to exit"
        exit
    }

    # Generate Private Key
    Write-Host "Generating private key..."
    try {
        Start-Process -FilePath "$apacheBinDir\openssl.exe" -ArgumentList "genrsa -out `"$certDir\server.key`" 2048" -NoNewWindow -Wait
        Write-Host "Private key generated: $certDir\server.key" -ForegroundColor Green
    } catch {
        Write-Host "Error generating private key: $_" -ForegroundColor Red
        Read-Host "Press Enter to exit"
        exit
    }

    # Create a temporary config file for CSR to avoid interactive prompts
    $opensslConfig = @"
[req]
distinguished_name = req_distinguished_name
req_extensions = v3_req
[req_distinguished_name]
commonName = Common Name (e.g. server FQDN or YOUR name)
commonName_default = localhost
[v3_req]
basicConstraints = CA:FALSE
keyUsage = nonRepudiation, digitalSignature, keyEncipherment
subjectAltName = @alt_names
[alt_names]
DNS.1 = localhost
DNS.2 = 127.0.0.1
"@
    Set-Content -Path "$certDir\openssl.cnf" -Value $opensslConfig

    # Generate Certificate Signing Request (CSR)
    Write-Host "Generating Certificate Signing Request (CSR) with Subject Alternative Names (SAN)..."
    try {
        Start-Process -FilePath "$apacheBinDir\openssl.exe" -ArgumentList "req -new -key `"$certDir\server.key`" -out `"$certDir\server.csr`" -config `"$certDir\openssl.cnf`" -extensions v3_req" -NoNewWindow -Wait
        Write-Host "Certificate Signing Request (CSR) generated with SANs: $certDir\server.csr" -ForegroundColor Green
    } catch {
        Write-Host "Error generating CSR: $_" -ForegroundColor Red
        Read-Host "Press Enter to exit"
        exit
    }

    # Generate Self-Signed Certificate
    Write-Host "Generating self-signed certificate with SAN (valid for 365 days)..."
    try {
        Start-Process -FilePath "$apacheBinDir\openssl.exe" -ArgumentList "x509 -req -days 365 -in `"$certDir\server.csr`" -signkey `"$certDir\server.key`" -out `"$certDir\server.crt`" -extfile `"$certDir\openssl.cnf`" -extensions v3_req" -NoNewWindow -Wait
        Write-Host "Self-signed certificate generated with SANs: $certDir\server.crt" -ForegroundColor Green
    } catch {
        Write-Host "Error generating self-signed certificate: $_" -ForegroundColor Red
        Read-Host "Press Enter to exit"
        exit
    }

    # Clean up temporary files - keep the OpenSSL config for reference
    Remove-Item -Path "$certDir\server.csr" -ErrorAction SilentlyContinue
    Write-Host "Cleaned up temporary files (keeping openssl.cnf for reference)."
    Read-Host "Press Enter to continue"
}

# --- 4. Configuring Apache (httpd.conf) ---
Write-Host ""
Write-Host "--- 4. Configuring Apache (httpd.conf) ---" -ForegroundColor Cyan
Write-Host "Modifying $apacheConfDir\httpd.conf to enable SSL module and include SSL config."
Write-Host ""

$confirm = Read-Host "Press Enter to CONFIGURE HTTPD.CONF or 'N' to skip this step"
if ($confirm -ne "N" -and $confirm -ne "n") {
    $httpdConfFile = "$apacheConfDir\httpd.conf"
    $httpdSslConfFile = "$apacheConfDir\extra\httpd-ssl.conf"

    # Enable mod_ssl
    try {
        $httpdContent = Get-Content -Path $httpdConfFile -Raw
        
        # Make backup if one doesn't already exist
        if (-not (Test-Path "$httpdConfFile.bak")) {
            Copy-Item -Path $httpdConfFile -Destination "$httpdConfFile.bak" -Force
            Write-Host "Created backup: $httpdConfFile.bak" -ForegroundColor Green
        }

        # Enable mod_ssl
        $httpdContent = $httpdContent -replace '#LoadModule ssl_module modules/mod_ssl.so', 'LoadModule ssl_module modules/mod_ssl.so'
        
        # Include httpd-ssl.conf
        $httpdContent = $httpdContent -replace '#Include conf/extra/httpd-ssl.conf', 'Include conf/extra/httpd-ssl.conf'
        
        # Save changes
        $httpdContent | Set-Content -Path $httpdConfFile
        Write-Host "SSL module enabled and SSL configuration included in httpd.conf" -ForegroundColor Green
    } catch {
        Write-Host "Error: Failed to modify httpd.conf: $_" -ForegroundColor Red
    }
    Read-Host "Press Enter to continue"
}

# --- 5. Configuring Apache (httpd-ssl.conf) ---
Write-Host ""
Write-Host "--- 5. Configuring Apache (httpd-ssl.conf) ---" -ForegroundColor Cyan
Write-Host "Modifying $httpdSslConfFile to use the new certificate and key,"
Write-Host "and setting DocumentRoot for HTTPS."
Write-Host ""

$confirm = Read-Host "Press Enter to CONFIGURE HTTPD-SSL.CONF or 'N' to skip this step"
if ($confirm -ne "N" -and $confirm -ne "n") {
    try {
        $sslContent = Get-Content -Path $httpdSslConfFile -Raw
        
        # Make backup if one doesn't already exist
        if (-not (Test-Path "$httpdSslConfFile.bak")) {
            Copy-Item -Path $httpdSslConfFile -Destination "$httpdSslConfFile.bak" -Force
            Write-Host "Created backup: $httpdSslConfFile.bak" -ForegroundColor Green
        }
        
        # Ensure Listen 443 is active
        $sslContent = $sslContent -replace '#Listen 443', 'Listen 443'
        $sslContent = $sslContent -replace 'Listen 0.0.0.0:443', 'Listen 443'
        $sslContent = $sslContent -replace 'Listen \[\:\:\]:443', 'Listen 443'
        Write-Host "Ensured 'Listen 443' is active in httpd-ssl.conf."

        # Set DocumentRoot for HTTPS
        $wwwDirEscaped = $wwwDir -replace '\\', '\\'
        $sslContent = $sslContent -replace 'DocumentRoot "\$\{SRVROOT\}/htdocs"', "DocumentRoot `"$wwwDirEscaped`""
        $sslContent = $sslContent -replace 'DocumentRoot "C:/Apache24/htdocs"', "DocumentRoot `"$wwwDirEscaped`""
        $sslContent = $sslContent -replace 'DocumentRoot "C:/wamp64/www"', "DocumentRoot `"$wwwDirEscaped`""
        Write-Host "DocumentRoot for HTTPS set to: $wwwDir"

        # Set ServerName for HTTPS
        $sslContent = $sslContent -replace '#ServerName www.example.com:443', 'ServerName localhost:443'
        $sslContent = $sslContent -replace 'ServerName www.example.com:443', 'ServerName localhost:443'
        Write-Host "ServerName for HTTPS set to: localhost:443"

        # Set SSLCertificateFile and SSLCertificateKeyFile
        $certDirEscaped = $certDir -replace '\\', '\\'
        $sslContent = $sslContent -replace 'SSLCertificateFile "\$\{SRVROOT\}/conf/server.crt"', "SSLCertificateFile `"$certDirEscaped\server.crt`""
        $sslContent = $sslContent -replace 'SSLCertificateKeyFile "\$\{SRVROOT\}/conf/server.key"', "SSLCertificateKeyFile `"$certDirEscaped\server.key`""
        $sslContent = $sslContent -replace 'SSLCertificateFile "C:/Apache24/conf/server.crt"', "SSLCertificateFile `"$certDirEscaped\server.crt`""
        $sslContent = $sslContent -replace 'SSLCertificateKeyFile "C:/Apache24/conf/server.key"', "SSLCertificateKeyFile `"$certDirEscaped\server.key`""
        $apacheVersionEscaped = $apacheVersion -replace '\.', '\.'
        $sslContent = $sslContent -replace "SSLCertificateFile `"C:/wamp64/bin/apache/$apacheVersionEscaped/conf/server.crt`"", "SSLCertificateFile `"$certDirEscaped\server.crt`""
        $sslContent = $sslContent -replace "SSLCertificateKeyFile `"C:/wamp64/bin/apache/$apacheVersionEscaped/conf/server.key`"", "SSLCertificateKeyFile `"$certDirEscaped\server.key`""
        
        # Save changes
        $sslContent | Set-Content -Path $httpdSslConfFile
        Write-Host "SSLCertificateFile set to: $certDir\server.crt" -ForegroundColor Green
        Write-Host "SSLCertificateKeyFile set to: $certDir\server.key" -ForegroundColor Green
    } catch {
        Write-Host "Error: Failed to modify httpd-ssl.conf: $_" -ForegroundColor Red
    }
    Read-Host "Press Enter to continue"
}

# --- 6. Configuring Virtual Hosts for SSL ---
Write-Host ""
Write-Host "--- 6. Configuring Virtual Hosts for SSL ---" -ForegroundColor Cyan
Write-Host "Searching for virtual host configurations and adding HTTPS support..."
Write-Host ""

$confirm = Read-Host "Press Enter to CONFIGURE VIRTUAL HOSTS for SSL or 'N' to skip this step"
if ($confirm -ne "N" -and $confirm -ne "n") {
    $vhostConfDir = "$apacheConfDir\extra"
    $vhostConfFile = "$vhostConfDir\httpd-vhosts.conf"

    # Check if httpd-vhosts.conf exists
    if (-not (Test-Path $vhostConfFile)) {
        Write-Host "Virtual hosts configuration file not found at: $vhostConfFile" -ForegroundColor Yellow
        Write-Host "Skipping virtual host configuration."
    } else {
        # Make sure httpd-vhosts.conf is included in httpd.conf
        $httpdContent = Get-Content -Path "$apacheConfDir\httpd.conf" -Raw
        $httpdContent = $httpdContent -replace '#Include conf/extra/httpd-vhosts.conf', 'Include conf/extra/httpd-vhosts.conf'
        $httpdContent | Set-Content -Path "$apacheConfDir\httpd.conf"
        Write-Host "'Include conf/extra/httpd-vhosts.conf' uncommented in httpd.conf."

        Write-Host "Processing virtual hosts in: $vhostConfFile"

        # Create a backup of the vhosts file if it doesn't already exist
        if (-not (Test-Path "$vhostConfFile.bak")) {
            Copy-Item -Path $vhostConfFile -Destination "$vhostConfFile.bak" -Force
            Write-Host "Created backup: $vhostConfFile.bak" -ForegroundColor Green
        }

        # Process virtual host configurations
        try {
            $vhostContent = Get-Content -Path $vhostConfFile -Raw
            $vhostPattern = '(?s)<VirtualHost\s+\*:80[^>]*>(.*?)</VirtualHost>'
            $vhostMatches = [regex]::Matches($vhostContent, $vhostPattern)
            
            $sslVhostCount = 0
            foreach ($match in $vhostMatches) {
                $vhostBlock = $match.Value
                
                # Extract ServerName
                $serverNameMatch = [regex]::Match($vhostBlock, 'ServerName\s+([^\r\n]+)')
                if ($serverNameMatch.Success) {
                    $serverName = $serverNameMatch.Groups[1].Value.Trim()
                    
                    # Extract DocumentRoot
                    $docRootMatch = [regex]::Match($vhostBlock, 'DocumentRoot\s+"([^"]+)"')
                    if ($docRootMatch.Success) {
                        $docRoot = $docRootMatch.Groups[1].Value
                        
                        # Create SSL VirtualHost block
                        $sslBlock = @"

<VirtualHost *:443>
    ServerName $serverName
    DocumentRoot "$docRoot/"
    SSLEngine on
    SSLCertificateFile "$certDir\server.crt"
    SSLCertificateKeyFile "$certDir\server.key"
    
    <Directory "$docRoot/">
        Options Indexes FollowSymLinks MultiViews
        AllowOverride All
        Require all granted
    </Directory>
</VirtualHost>
"@
                        
                        # Add SSL block if it doesn't already exist
                        $sslPattern = "(?s)<VirtualHost\s+\*:443[^>]*>\s*ServerName\s+$([regex]::Escape($serverName))"
                        if (-not [regex]::IsMatch($vhostContent, $sslPattern)) {
                            $vhostContent += $sslBlock
                            Write-Host "Added SSL VirtualHost for $serverName" -ForegroundColor Green
                            $sslVhostCount++
                        }
                    }
                }
            }
            
            # Write back the updated content
            $vhostContent | Set-Content -Path $vhostConfFile
            
            if ($sslVhostCount -gt 0) {
                Write-Host "Successfully created $sslVhostCount SSL VirtualHost configurations." -ForegroundColor Green
            } else {
                Write-Host "No virtual hosts found or all already have SSL configurations." -ForegroundColor Yellow
            }
        } catch {
            Write-Host "Error processing virtual hosts: $_" -ForegroundColor Red
        }

        Write-Host ""
        Write-Host "Don't forget to add entries to your hosts file for all virtual hosts." -ForegroundColor Yellow
        Write-Host "Windows hosts file is located at: C:\Windows\System32\drivers\etc\hosts"
        Write-Host ""
        Write-Host "For each virtual host, you should have an entry like:"
        Write-Host "127.0.0.1  yoursite.local"
        Write-Host ""
    }
    Read-Host "Press Enter to continue"
}

# --- Complete ---
Write-Host ""
Write-Host "=================================================================" -ForegroundColor Green
Write-Host "Configuration Complete!" -ForegroundColor Green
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
Write-Host "2. TEST HTTPS:" -ForegroundColor White
Write-Host "   - Open your web browser (Chrome, Edge, Firefox, etc.) and navigate to:"
Write-Host "     https://localhost/"
Write-Host "   - If you configured virtual hosts, you can also test them with:"
Write-Host "     https://yoursite.local/ (replace with your actual virtual host names)"
Write-Host "   - You will likely see a privacy or security warning (e.g., ""Your connection is not private"","
Write-Host "     ""Potential Security Risk"", or ""This site is not secure"")."
Write-Host "     This is NORMAL because you are using a self-signed certificate that is not issued"
Write-Host "     by a trusted Certificate Authority."
Write-Host "   - To proceed, you'll need to bypass this warning. Look for options like:"
Write-Host "     'Advanced' -> 'Proceed to localhost (unsafe)'"
Write-Host "     'More info' -> 'Accept the Risk and Continue'"
Write-Host ""
Write-Host "3. (OPTIONAL) TRUST THE CERTIFICATE (To avoid browser warnings in the future):" -ForegroundColor White
Write-Host "   To stop seeing browser warnings for 'https://localhost/', you can manually trust"
Write-Host "   the self-signed certificate in your operating system's or browser's certificate store."
Write-Host "   - For Chrome/Edge (Windows):"
Write-Host "     a. Go to https://localhost/ and click on the 'Not secure' or 'Certificate error'"
Write-Host "        indicator in the address bar."
Write-Host "     b. Click 'Certificate' (or 'Connection is secure' -> 'Certificate is valid') ->"
Write-Host "        'Details' tab -> 'Copy to File...' -> 'Next' ->"
Write-Host "        Select 'DER encoded binary X.509 (.CER)' -> 'Next'."
Write-Host "     c. Save it as 'localhost.cer' (e.g., to your Desktop)."
Write-Host "     d. Open 'Manage computer certificates' (search for it in the Windows Start Menu)."
Write-Host "     e. In the Certificate Manager, navigate to 'Trusted Root Certification Authorities' -> 'Certificates'."
Write-Host "     f. Right-click on 'Certificates' -> 'All Tasks' -> 'Import...' -> 'Next'."
Write-Host "     g. Browse to the 'localhost.cer' file you saved -> 'Next'."
Write-Host "     h. Select 'Place all certificates in the following store' and ensure"
Write-Host "        'Trusted Root Certification Authorities' is selected -> 'Next' -> 'Finish'."
Write-Host "     i. Restart your web browser completely."
Write-Host "   - For Firefox:"
Write-Host "     a. Go to Firefox 'Options' (three lines menu) -> 'Privacy & Security'."
Write-Host "     b. Scroll down to 'Certificates' section and click 'View Certificates...'."
Write-Host "     c. In the 'Authorities' tab, click 'Import...'."
Write-Host "     d. Browse to your certificate file: '$certDir\server.crt'."
Write-Host "     e. Check the box 'Trust this CA to identify websites.' and click 'OK'."
Write-Host "     f. Click 'OK' again to close the Certificate Manager."
Write-Host "     g. Restart Firefox."
Write-Host ""
Write-Host "Script finished." -ForegroundColor Cyan
Read-Host "Press Enter to exit"