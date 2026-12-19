#!/bin/sh
# Rodar NO TELEFONE (SSH, usuario phablet) depois de cada reinicio:  sudo sh ~/prep-android.sh [armhf|aarch64]
# Faz uma copia editada do config do container Android em /tmp (o original fica em rootfs somente leitura).
ARCH=${1:-armhf}
lxc-stop -n android -k 2>/dev/null
cp /var/lib/lxc/android/config /tmp/android.config
sed -i -e 's|^lxc.mount.entry = /vendor vendor bind rbind 0 0|#&|' -e 's|^lxc.mount.entry = /android/efs efs bind bind 0 0|#&|' /tmp/android.config
sed -i "s/^lxc.arch = .*/lxc.arch = $ARCH/" /tmp/android.config
echo "Linhas que devem aparecer (vendor e efs comentadas):"
grep -n -E "efs|vendor|arch" /tmp/android.config
