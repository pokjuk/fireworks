# fireworks 🎆

터미널에서 10부터 1까지 카운트다운을 하고 폭죽을 터뜨린 뒤 **HAPPY NEW YEAR**를 띄웁니다.
Windows와 macOS에서 됩니다. 화면에 있던 글자는 지우지 않고 빈 곳에서만 터집니다.

A New Year countdown and fireworks for your Windows or macOS terminal, drawn in place without clearing what is on screen.

## 실행 / Run

설치하지 않고 한 번만 실행합니다. 파일이나 설정을 남기지 않습니다.

**Windows** - PowerShell에 붙여넣으세요.

```powershell
irm https://raw.githubusercontent.com/pokjuk/fireworks/main/fireworks-show.ps1 | iex
```

**macOS** - 터미널(Terminal)에 붙여넣으세요.

```sh
curl -fsSL https://raw.githubusercontent.com/pokjuk/fireworks/main/fireworks.pl | perl
```

인터넷에서 받은 코드를 바로 실행하는 방식이니, 실행하기 전에 코드를 확인해 보세요: [fireworks-show.ps1](fireworks-show.ps1) (Windows), [fireworks.pl](fireworks.pl) (macOS).

아무 키나 누르면 멈춥니다. 12월 31일 23:59:50에 실행하면 자정에 터집니다.

## 옵션 / Options

| 옵션 | 뜻 | 기본값 |
|---|---|---|
| `-Countdown 5` | 카운트다운 길이(초), `0`이면 바로 시작 | 10 |
| `-Seconds 20` | 카운트다운 뒤 폭죽 시간(초) | 60 |

**Windows**

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/pokjuk/fireworks/main/fireworks-show.ps1))) -Countdown 5 -Seconds 20
```

**macOS**

```sh
curl -fsSL https://raw.githubusercontent.com/pokjuk/fireworks/main/fireworks.pl | perl - -Countdown 5 -Seconds 20
```

이 저장소를 내려받았다면 Windows는 `fireworks.cmd`, macOS는 `perl fireworks.pl`로 실행해도 됩니다.

## 예전에 설치했다면 / Uninstall

지금은 설치 방식을 제공하지 않습니다. 이전에 설치했다면 이렇게 지울 수 있습니다.

```powershell
irm https://raw.githubusercontent.com/pokjuk/fireworks/main/uninstall.ps1 | iex
```

```sh
curl -fsSL https://raw.githubusercontent.com/pokjuk/fireworks/main/uninstall.sh | sh
```

## 요구 사항 / Requirements

- Windows 10 이상, Windows PowerShell 5.1 (기본 포함)
- macOS, Perl 5 (기본 포함). Perl과 curl이 있는 Linux에서도 됩니다.

## 라이선스 / License

[MIT](LICENSE)
