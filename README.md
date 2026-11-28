# TC-Acer1410

Remix do Tiny Core Linux 17.x (64 bits) para o Acer Aspire 1410 (Celeron ULV 723, 2 GB de RAM).
Traz desktop JWM, Wi-Fi gráfico, ícone de bateria, teclado ABNT2, economia de energia e o instalador oficial.

## Baixar a ISO pronta

Vá em **[Releases](../../releases/latest)** e baixe `TC-Acer1410.iso`, depois siga a seção 2. A ISO é gerada automaticamente pelo GitHub (aba **Actions** → *Gerar ISO* → *Run workflow*).

**Status: ainda não testado no Acer.** O build na nuvem é a primeira execução contra o repositório real do Tiny Core; se a aba Actions mostrar falha, o log diz qual extensão ou passo falhou.

## 1. Gerar a ISO você mesmo (opcional, num PC Linux)

```
sudo apt install curl cpio xorriso isolinux     # Debian/Ubuntu/Mint
sh build.sh check      # confere espelho, kernel e se todas as extensões existem
sh build.sh            # gera TC-Acer1410.iso (baixa algumas centenas de MB na primeira vez)
```

Se o `check` listar extensões "NÃO encontradas", me envie a saída. Se disser que o espelho está desatualizado, tente `MIRROR=http://repo.tinycorelinux.net sh build.sh check`.

## 2. Gravar no pendrive

Use [Ventoy](https://www.ventoy.net) ou [Rufus](https://rufus.ie) (modo ISO). Se o build não avisou sobre `isohdpfx.bin`, `dd` também funciona.

## 3. Testar sem instalar

Inicie pelo pendrive (F12 na inicialização do Acer). Abra **Diagnóstico de hardware** no menu e me envie o arquivo `diagnostico-acer1410.txt`. Ele mostra o modelo do Wi-Fi, se a CPU tem SpeedStep (`est`) e o que o kernel recusou carregar.

## 4. Instalar no disco

Menu → **TC-Install** (instalador oficial, [guia](https://tinycorelinux.mirrorservice.org/install.html)):

1. Tipo **Frugal**, destino a partição do disco, formato **ext4**.
2. Marque a opção de instalar extensões do diretório CDE/TCE e aponte para a pasta `cde` do pendrive.
3. Em "boot codes", cole: `quiet laptop noutc tz=GMT+3 kmap=br-abnt2` (`GMT+3` significa UTC−3, horário de Brasília)

## 5. Primeiro uso

- **Wi-Fi:** ícone de rede na bandeja.
- **Navegador:** menu → Instalar Firefox (baixa a versão oficial; só na primeira vez).
- **Seus arquivos:** menu → Salvar configurações antes de desligar.

## Decisões e limites

- **64 bits:** o Firefox de 32 bits perdeu suporte; o ESR 140 de 32 bits encerrou em 29/09/2026 ([Mozilla](https://blog.mozilla.org/futurereleases/2025/09/05/firefox-32-bit-linux-support-to-end-in-2026/), [datas](https://endoflife.ai/article-firefox-esr-eol)). O ULV 723 suporta Intel 64 ([Notebookcheck](https://www.notebookcheck.net/Intel-Celeron-M-723-Notebook-Processor.35024.0.html)).
- **Bateria:** sem garantia das 9 h. O ULV 723 pode não ter SpeedStep (o diagnóstico confirma) e a bateria tem mais de uma década. Os ajustes de energia estão em `overlay/usr/local/sbin/economia-energia`.
- **Vídeo:** CPU de um núcleo a 1,2 GHz; use vídeos em 360p/480p.
- **Idioma:** apenas os elementos criados aqui estão em português; as ferramentas do Tiny Core continuam em inglês.
- **Não verificados:** presença da bandeja do sistema no JWM padrão (ícones de rede/bateria), aparecimento dos itens `.desktop` no menu, e o modelo exato do Wi-Fi.

## Referências

[Core Book](https://ftp.icm.edu.pl/packages/linux-tinycorelinux/corebook.pdf) · [Tiny Core 17.1](https://forum.tinycorelinux.net/index.php/topic,28211.msg183599.html) · [wifi-manager](https://dk-01.installer.hardenedbsd.org/tinycorelinux/16.x/x86/tcz/wifi-manager.tcz.info) · [yad notification](https://sourceforge.net/p/yad-dialog/wiki/NotificationIcon)
