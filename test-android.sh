#!/bin/sh
# Rodar NO TELEFONE (SSH, usuario phablet):  sudo sh ~/test-android.sh [segundos]
# Inicia o container Android por N segundos (padrao 9), para, e salva o log bruto do kernel.
S=${1:-9}
[ -f /tmp/android.config ] || { echo "Falta /tmp/android.config. Rode antes: sudo sh ~/prep-android.sh"; exit 1; }
lxc-stop -n android -k 2>/dev/null
rm -rf /dev/__properties__/*
dmesg -C
lxc-start -n android -d -f /tmp/android.config -l DEBUG -o /tmp/lxc-test.log -- /init
sleep "$S"
lxc-stop -n android -k
dmesg > /tmp/rawlog2.txt
echo "linhas do log: $(wc -l < /tmp/rawlog2.txt)"
echo "voltas do init (Reboot ending): $(grep -c 'Reboot ending' /tmp/rawlog2.txt)"
