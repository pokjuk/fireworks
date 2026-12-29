# fireworks 🎆

터미널에서 10부터 1까지 카운트다운을 하고 폭죽을 터뜨린 뒤 **HAPPY NEW YEAR**를 띄웁니다.
Windows와 macOS에서 됩니다. 화면에 있던 글자는 지우지 않고 빈 곳에서만 터집니다.

A New Year countdown and fireworks for your Windows or macOS terminal, drawn in place without clearing what is on screen.

## 설치 / Install

관리자 권한은 필요 없습니다.

**Windows** - PowerShell에 붙여넣으세요.

```powershell
irm https://raw.githubusercontent.com/pokjuk/fireworks/main/install.ps1 | iex
```

**macOS** - 터미널(Terminal)에 붙여넣으세요. 설치가 끝나면 바로 시작합니다.

```sh
curl -fsSL https://raw.githubusercontent.com/pokjuk/fireworks/main/install.sh | sh && ~/.fireworks/fireworks
```

다음부터는 새 터미널에서 `fireworks`만 치면 됩니다.

홈 폴더의 `.fireworks`에 저장하고 그 폴더를 PATH에 추가합니다. macOS에서는 `~/.zshrc`(bash는 `~/.bash_profile`)에 한 줄이 추가됩니다.

## 사용 / Usage

```
fireworks
```

| 옵션 | 뜻 | 기본값 |
|---|---|---|
| `-Countdown 5` | 카운트다운 길이(초), `0`이면 바로 시작 | 10 |
| `-Seconds 20` | 카운트다운 뒤 폭죽 시간(초) | 60 |

아무 키나 누르면 멈춥니다. 12월 31일 23:59:50에 실행하면 자정에 터집니다.

설치하지 않고 쓰려면 이 저장소를 내려받아 Windows는 `fireworks.cmd`, macOS는 `perl fireworks.pl`을 실행하세요.

## 제거 / Uninstall

**Windows**

```powershell
irm https://raw.githubusercontent.com/pokjuk/fireworks/main/uninstall.ps1 | iex
```

**macOS**

```sh
curl -fsSL https://raw.githubusercontent.com/pokjuk/fireworks/main/uninstall.sh | sh
```

## 요구 사항 / Requirements

- Windows 10 이상, Windows PowerShell 5.1 (기본 포함)
- macOS, Perl 5 (기본 포함). Perl과 curl이 있는 Linux에서도 됩니다.

## 라이선스 / License

[MIT](LICENSE)
