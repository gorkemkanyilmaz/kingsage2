# Yedekli Backend Mimarisi (Cloudflare Tunnel)

Bu belge, Taht ve Kılıç (KingsAge 2) istemcisinin App Store incelemesinde ve
gerçek oyuncu ağlarında **her zaman** bir backend'e ulaşabilmesi için kurulan
yedekli yapıyı açıklar.

> Önemli: Bu yapı yalnızca `tahtkilic-*` servislerini kullanır. PartyGames
> (`cloudflared-tunnel.service`, `mobiloyun-backend`, `mobiloyun-staging`,
> port 3000/3001 ve ilgili nginx rotaları) bu yapıdan **hiçbir şekilde**
> etkilenmez.

## 1. Neden gerekli?

- Oracle sunucusunun genel bir IPv6 adresi yoktur.
- App Review cihazları çoğunlukla IPv6-only / NAT64 ağlarındadır.
- `92.5.113.251.nip.io` yalnızca IPv4 sunduğu için bu ağlarda erişilemez.
- Cloudflare anycast ağı hem IPv4 hem IPv6 sunduğu için tüneller bu açığı kapatır.

## 2. Uç noktalar

| Rol | Adres | IPv6 | Not |
| --- | --- | --- | --- |
| Birincil | `https://92.5.113.251.nip.io/tahtkilic` | Hayır | Oracle + nginx, `/tahtkilic` öneki var |
| Sabit yedek | `https://tahtkilic-oracle.tailbed2be.ts.net` | Evet | Tailscale Funnel → `127.0.0.1:8085`, adresi değişmez |
| Yedek 1 | `https://lighter-truck-northeast-bikini.trycloudflare.com` | Evet | `cloudflared-tahtkilic.service` |
| Yedek 2 | `https://insider-minutes-pubs-arrangement.trycloudflare.com` | Evet | `cloudflared-tahtkilic-2.service` |

Cloudflare hızlı tünellerinin (`trycloudflare.com`) adresi servis yeniden
başlatıldığında değişebilir. Bu yüzden adresler istemciye **gömülü sabit değer**
olarak değil, sunucunun yayınladığı keşif ucu üzerinden verilir.

### Keşif ucu: `GET /api/endpoints`

```json
{
  "ok": true,
  "game": "Taht ve Kilic (KingsAge 2)",
  "updated_unix": 1795974521,
  "primary": "https://92.5.113.251.nip.io/tahtkilic",
  "servers": [
    "https://92.5.113.251.nip.io/tahtkilic",
    "https://tahtkilic-oracle.tailbed2be.ts.net",
    "https://lighter-truck-northeast-bikini.trycloudflare.com",
    "https://insider-minutes-pubs-arrangement.trycloudflare.com"
  ],
  "tunnels": {
    "cloudflared-tahtkilic.service": { "active": true, "healthy": true, "url": "..." },
    "cloudflared-tahtkilic-2.service": { "active": true, "healthy": true, "url": "..." }
  }
}
```

- Oracle'da bu yanıt `/home/ubuntu/tahtkilic-backend/endpoints.json` dosyasından okunur.
- Dosyayı `tunnel_watchdog.py` dakikada bir günceller.
- Vercel dağıtımında dosya yoksa `TVK_SERVERS` ortam değişkeni (virgülle ayrılmış)
  veya bilinen varsayılan tüneller kullanılır.

## 3. İstemci tarafı (NetworkManager.gd)

1. Açılışta `check_server()` sırayla adayları dener: birincil → yedek 1 → yedek 2.
2. Başarılı sağlık yanıtından sonra `/api/endpoints` çağrılır ve güncel adresler
   aday listesine birleştirilir.
3. Sunucunun artık bildirmediği eski `trycloudflare.com` adresleri listeden çıkarılır.
4. 5 dakikada bir keşif yenilenir; ayrıca başarılı girişten sonra da çalışır.
5. Taşıma hatası, zaman aşımı veya 5xx yanıtında adres bir sonraki adaya döner.
   **POST istekleri otomatik tekrarlanmaz** (çift işlem olmaması için); bir sonraki
   istek yeni adrese gider.
6. Başarılı yanıt rotasyon sayacını sıfırlar.

Web/özel kaynaklı adresler (ör. `http://localhost:8000`) keşifle ezilmez.

## 4. Sunucu tarafı bileşenleri

| Dosya | Görev |
| --- | --- |
| `server/deploy/cloudflared-tahtkilic-2.service` | İkinci bağımsız hızlı tünel |
| `server/deploy/tunnel_watchdog.py` | URL'leri loglardan okur, `endpoints.json` yazar, sağlık kontrolü yapar |
| `server/deploy/tahtkilic-tunnel-watchdog.service` | Watchdog servisi |
| `server/deploy/tahtkilic-tunnel-watchdog.timer` | Dakikada bir çalıştırır |
| `server/deploy/install_redundancy.sh` | Kurulumu tekrar çalıştırılabilir şekilde yapar |
| `tailscaled.service` | Tailscale Funnel'ı ayakta tutar (sabit adres) |

Watchdog yalnızca şu servisleri yönetir:

- `cloudflared-tahtkilic.service`
- `cloudflared-tahtkilic-2.service`
- `tailscaled.service` (yalnızca kapalıysa yeniden başlatır)

`cloudflared-tunnel.service` (PartyGames) listede yoktur ve asla dokunulmaz.

### Tailscale Funnel (sabit adres)

```bash
# Kurulum (bir kez)
curl -fsSL https://tailscale.com/install.sh | sh
sudo tailscale up --auth-key=file:/tmp/ts-authkey \
  --hostname=tahtkilic-oracle --accept-dns=false --ssh=false

# 443 -> 127.0.0.1:8085, arka planda kalıcı
sudo tailscale funnel --bg 8085

# Durum
sudo tailscale funnel status
```

Adres: `https://tahtkilic-oracle.tailbed2be.ts.net` (IPv4 + IPv6).
`--accept-dns=false` sunucunun mevcut DNS ayarlarını korur; PartyGames etkilenmez.

### Kurulum / güncelleme

```bash
scp -i key.key server/deploy/* ubuntu@92.5.113.251:/tmp/
ssh -i key.key ubuntu@92.5.113.251 "sudo bash /tmp/install_redundancy.sh"
```

### Durum kontrolü

```bash
systemctl status cloudflared-tahtkilic.service cloudflared-tahtkilic-2.service
systemctl status tahtkilic-tunnel-watchdog.timer
tail -n 50 /var/log/tahtkilic-tunnel-watchdog.log
cat /home/ubuntu/tahtkilic-backend/endpoints.json
```

## 5. Yerel doğrulama

```bash
python tools/check_backend_endpoints.py
```

Beklenen çıktı: birincil + sabit Tailscale adresi + iki tünel `OK`,
en az üç uç nokta `IPv6`.

Godot uçtan uca testi:

```bash
tools/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path game \
  -s tests/test_backend_failover.gd
```

Bu test keşif birleştirme, eski tünel temizliği, rotasyon ve dört canlı uç noktayı
doğrular.

## 6. Bilinen sınırlar ve kalıcı çözüm

Hızlı tüneller ücretsizdir ancak adresleri rastgeledir ve servis yeniden
başlatıldığında değişir. Watchdog bu değişimi istemciye yayınlar. Sabit adres
ihtiyacı **Tailscale Funnel** ile karşılanmıştır:

- Adres: `https://tahtkilic-oracle.tailbed2be.ts.net`
- IPv4 + IPv6, alan adı gerekmez, yeniden başlatmada değişmez.
- Auth key yalnızca kurulumda kullanılır; anahtar süresi dolduktan sonra
  Tailscale admin panelinden iptal edilebilir.

Alternatif / gelecekteki seçenekler:

1. **Cloudflare Named Tunnel (sınırsız trafik)**
   - Bir alan adının Cloudflare hesabına eklenmesi gerekir.
   - Gerekli: alan adı + Cloudflare hesabı + `cloudflared tunnel login` yetkisi.
   - Sonuç: `https://tahtkilic.<alanadiniz>` gibi sabit, IPv4/IPv6 adres.

2. **ngrok ücretsiz statik alan adı**
   - Gerekli: ngrok hesabı.
   - Sınır: aylık 1 GB trafik.

Sabit adres seçildiğinde yapılacak değişiklik yalnızca `NetworkManager.gd`
içindeki `DEFAULT_SERVER_URL` / yedek sabitlerini ve sunucudaki tünel servisini
güncellemek olur; keşif ve rotasyon mantığı aynen çalışmaya devam eder.

## 7. Sorun giderme

- **`/api/endpoints` yalnızca birincil dönüyor:** `endpoints.json` henüz
  yazılmamış olabilir. `systemctl start tahtkilic-tunnel-watchdog.service` ile
  elle çalıştırın ve logu kontrol edin.
- **Tünel adresi değişti:** Watchdog 60 saniye içinde yeni adresi yazar; istemci
  en geç 5 dakikada keşfeder. Uygulama yeniden açılırsa hemen alır.
- **Oracle iç DNS'i yeni `trycloudflare.com` adını çözemiyor:** Watchdog
  `dig @1.1.1.1` + `curl --resolve` yedeğini kullanır; bu beklenen bir durumdur.
- **PartyGames etkilendi mi?** `systemctl status cloudflared-tunnel.service`
  ile kontrol edin. Bu yapıdaki hiçbir betik o servise dokunmaz.
