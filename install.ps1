# 동원출하서포터 설치. 프로그램 파일 하나를 받아 사용자 폴더에 넣고 바탕화면에 바로가기를 만든다.
# 관리자 권한은 필요 없다. 공개 저장소에 있으므로 프로그램은 암호화돼 있고, 설치 코드를 알아야 열린다.
#
#   powershell -NoExit -c "[Net.ServicePointManager]::SecurityProtocol='Tls12'; irm https://raw.githubusercontent.com/Superman-im/gisa-board-auth/update/install.ps1 | iex"
# Tls12: 오래된 Windows 는 기본값으로 GitHub 에 연결하지 못한다. -NoExit: 연결부터 실패해도 창이 닫히지 않아 이유가 보인다.
& {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    $name = '동원출하서포터'
    $from = 'https://raw.githubusercontent.com/Superman-im/gisa-board-auth/update/setup.bin'
    $folder = Join-Path $env:LOCALAPPDATA $name
    $program = Join-Path $folder "$name.exe"

    # 구성: 확인값 32 | 소금 16 | 시작값 16 | 암호문. 확인값은 뒤의 셋을 모두 덮는다. 코드가 틀리면 $null.
    function Open-Setup([byte[]]$setup, [string]$code) {
        $keys = [Security.Cryptography.Rfc2898DeriveBytes]::new($code, [byte[]]$setup[32..47], 100000)
        $aes = [Security.Cryptography.Aes]::Create()
        $aes.Key = $keys.GetBytes(32)
        $aes.IV = [byte[]]$setup[48..63]
        $sum = [Security.Cryptography.HMACSHA256]::new($keys.GetBytes(32)).ComputeHash($setup, 32, $setup.Length - 32)
        if ([Convert]::ToBase64String($sum) -cne [Convert]::ToBase64String([byte[]]$setup[0..31])) { return $null }
        return , $aes.CreateDecryptor().TransformFinalBlock($setup, 64, $setup.Length - 64)
    }

    try {
        if (Get-Process | Where-Object { $_.Path -eq $program }) { throw "${name}가 켜져 있습니다. 끄고 다시 하세요." }
        Write-Host "${name}를 받는 중입니다..."
        $setup = (Invoke-WebRequest -UseBasicParsing $from).RawContentStream.ToArray()

        $bytes = $null
        for ($try = 0; $try -lt 3 -and $null -eq $bytes; $try++) {
            $code = (Read-Host '설치 코드').ToUpperInvariant() -replace '[^A-Z0-9]', ''
            $bytes = Open-Setup $setup $code
            if ($null -eq $bytes) { Write-Host '설치 코드가 맞지 않습니다. 한/영 키를 확인하세요.' -ForegroundColor Yellow }
        }
        if ($null -eq $bytes) { throw '설치하지 않았습니다.' }

        [void](New-Item -ItemType Directory -Force $folder)
        $fresh = Join-Path $folder "$($name)_설치중.exe"
        [IO.File]::WriteAllBytes($fresh, $bytes)
        Move-Item -LiteralPath $fresh $program -Force

        $link = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) "$name.lnk"))
        $link.TargetPath = $program
        $link.WorkingDirectory = $folder
        $link.Save()

        Write-Host "설치했습니다. 바탕화면의 ${name}를 누르면 켜집니다." -ForegroundColor Green
        Start-Process -FilePath $program
    }
    catch {
        Write-Host "설치 실패: $($_.Exception.Message)" -ForegroundColor Red
        [void](Read-Host 'Enter 를 누르면 끝납니다')
    }
}
