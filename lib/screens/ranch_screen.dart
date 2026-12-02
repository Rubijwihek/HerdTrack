import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/herd_store.dart';
import '../models/cow.dart';
import '../models/ranch.dart';
import '../services/ble_telemetry_service.dart';
import '../theme/app_theme.dart';
import '../widgets/art/farm_scene.dart';
import '../widgets/common.dart';
import '../widgets/map/ranch_map.dart';

class RanchScreen extends StatefulWidget {
  const RanchScreen({super.key});

  @override
  State<RanchScreen> createState() => _RanchScreenState();
}

class _RanchScreenState extends State<RanchScreen> {
  double? _radiusDraft;

  Future<void> _editField(String title, String initial, RanchSettings Function(String) apply) async {
    final value = await showDialog<String>(
      context: context,
      builder: (context) => _TextDialog(title: title, initial: initial),
    );
    if (value == null || value.trim().isEmpty || !mounted) return;
    final store = HerdScope.read(context);
    await store.updateRanch(apply(value.trim()));
  }

  Future<void> _editCoordinates(RanchSettings ranch) async {
    final initial = '${ranch.centerLat.toStringAsFixed(6)}, ${ranch.centerLng.toStringAsFixed(6)}';
    final value = await showDialog<String>(
      context: context,
      builder: (context) => _TextDialog(title: 'Centro del rancho (lat, lon)', initial: initial),
    );
    if (value == null || !mounted) return;
    final parts = value.split(',');
    if (parts.length != 2) return;
    final lat = double.tryParse(parts[0].trim());
    final lng = double.tryParse(parts[1].trim());
    if (lat == null || lng == null) return;
    await HerdScope.read(context).centerRanchAt(lat, lng);
  }

  Future<void> _pickLiveCow(HerdStore store) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
          children: [
            Text('Vincular collar VACA01', style: AppText.title(18)),
            const SizedBox(height: 6),
            Text('Elige qué vaca del hato se moverá con las coordenadas reales del collar:', style: AppText.body(13)),
            const SizedBox(height: 12),
            for (final Cow c in store.cows)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(c.name, style: AppText.title(15)),
                subtitle: Text('#${c.tag} · ${c.breed}', style: AppText.label(12.5)),
                trailing: c.id == store.liveCowId ? const Icon(Icons.check_circle_rounded, color: AppColors.green) : null,
                onTap: () => Navigator.pop(context, c.id),
              ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) {
      await store.setLiveCow(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = HerdScope.of(context);
    final ranch = store.ranch;
    final cows = store.cows;
    final ble = store.ble;
    final pkt = ble.lastPacket;
    final top = MediaQuery.paddingOf(context).top;
    final radius = (_radiusDraft ?? ranch.radiusM).clamp(20.0, 1200.0);
    final insideAtRadius = cows.where((c) => store.metersOf(c).distance <= radius).length;
    final areaHa = math.pi * radius * radius / 10000;
    final avgBattery = cows.isEmpty ? 0 : cows.fold<int>(0, (s, c) => s + c.battery) ~/ cows.length;
    final lowBattery = cows.where((c) => c.lowBattery).length;

    return ScrollScrim(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(18, top + 14, 18, 0),
            sliver: SliverList.list(
              children: [
                Text('Mi rancho', style: AppText.display(32)),
                const SizedBox(height: 4),
                Text('Perfil, perímetro y collares GPS', style: AppText.body(14)),
                const SizedBox(height: 18),
                _RanchHero(ranch: ranch, headCount: cows.length),
                const SizedBox(height: 16),
                SectionCard(
                  title: 'Perímetro GPS',
                  icon: Icons.radar_rounded,
                  child: Column(
                    children: [
                      Row(
                        children: [
                          SizedBox(
                            width: 128,
                            height: 128,
                            child: CustomPaint(
                              painter: MiniRanchMapPainter(
                                radiusM: radius,
                                points: [
                                  for (final c in cows) (store.metersOf(c), store.metersOf(c).distance <= radius),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text.rich(
                                  TextSpan(
                                    text: '${radius.round()}',
                                    style: AppText.display(34),
                                    children: [
                                      TextSpan(
                                        text: ' m',
                                        style: AppText.title(18, color: AppColors.muted),
                                      ),
                                    ],
                                  ),
                                ),
                                Text('radio del cerco virtual', style: AppText.label(12.5)),
                                const SizedBox(height: 10),
                                _Line(icon: Icons.crop_free_rounded, text: '${areaHa.round()} ha cubiertas'),
                                const SizedBox(height: 4),
                                _Line(
                                  icon: Icons.verified_rounded,
                                  text: '$insideAtRadius de ${cows.length} vacas dentro',
                                  color: insideAtRadius == cows.length ? AppColors.green : AppColors.amber,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Slider(
                        value: radius,
                        min: 20,
                        max: 1200,
                        divisions: 59,
                        label: '${radius.round()} m',
                        onChanged: (v) => setState(() => _radiusDraft = v),
                        onChangeEnd: (v) async {
                          await store.updateRanch(ranch.copyWith(radiusM: v));
                          if (mounted) setState(() => _radiusDraft = null);
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('20 m', style: AppText.label(11)),
                            Text('1.2 km', style: AppText.label(11)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text('Recibirás una alerta cuando una vaca cruce el cerco.', style: AppText.label(12)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SectionCard(
                  title: 'Estación base BLE',
                  icon: Icons.bluetooth_connected_rounded,
                  iconColor: ble.isConnected ? AppColors.green : AppColors.sky,
                  iconTint: ble.isConnected ? AppColors.greenLight : AppColors.skyLight,
                  trailing: StatusPill(
                    label: switch (ble.state) {
                      BleLinkState.connected => 'Conectado',
                      BleLinkState.scanning => 'Buscando...',
                      BleLinkState.connecting => 'Conectando...',
                      BleLinkState.error => 'Error',
                      BleLinkState.disconnected => 'Sin enlace',
                    },
                    color: ble.isConnected
                        ? AppColors.green
                        : (ble.state == BleLinkState.error ? AppColors.red : AppColors.sky),
                    tint: ble.isConnected
                        ? AppColors.greenLight
                        : (ble.state == BleLinkState.error ? AppColors.redLight : AppColors.skyLight),
                    dense: true,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(ble.statusMessage, style: AppText.body(13)),
                      const SizedBox(height: 12),
                      PrimaryButton(
                        label: ble.isConnected
                            ? 'Desconectar estación base'
                            : (ble.isBusy ? 'Buscando...' : 'Conectar a HerdTrack-Base'),
                        icon: ble.isConnected ? Icons.bluetooth_disabled_rounded : Icons.bluetooth_searching_rounded,
                        height: 48,
                        color: ble.isConnected ? AppColors.redLight : AppColors.green,
                        foreground: ble.isConnected ? AppColors.red : Colors.white,
                        onTap: ble.isBusy ? null : () => ble.isConnected ? ble.disconnect() : ble.connect(),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          _Mini(
                            value: pkt?.rssi != null ? '${pkt!.rssi} dBm' : '--',
                            label: 'Señal LoRa',
                            color: AppColors.sky,
                          ),
                          const SizedBox(width: 8),
                          _Mini(
                            value: pkt?.snr != null ? '${pkt!.snr!.toStringAsFixed(1)} dB' : '--',
                            label: 'SNR',
                            color: AppColors.green,
                          ),
                          const SizedBox(width: 8),
                          _Mini(
                            value: pkt != null ? '${pkt.satellites}' : '--',
                            label: pkt?.hasValidCoordinates == true ? 'GPS Real' : 'Satélites',
                            color: pkt?.hasValidCoordinates == true ? AppColors.green : AppColors.amber,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _EditRow(
                        label: 'Collar real',
                        value: store.liveCow == null ? 'Sin vacas' : '${store.liveCow!.name} (#${store.liveCow!.tag})',
                        onTap: cows.isEmpty ? null : () => _pickLiveCow(store),
                      ),
                      if (pkt != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(12)),
                          child: Text(
                            'Última trama (#${ble.packetCount}): ${pkt.raw}',
                            style: AppText.label(11.5, color: AppColors.inkSoft),
                          ),
                        ),
                      ],
                      if (pkt?.hasValidCoordinates == true) ...[
                        const SizedBox(height: 12),
                        PrimaryButton(
                          label: 'Fijar centro en el collar',
                          icon: Icons.my_location_rounded,
                          height: 46,
                          color: AppColors.skyLight,
                          foreground: AppColors.sky,
                          onTap: () => store.centerRanchAt(pkt!.lat, pkt.lng),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SectionCard(
                  title: 'Collares GPS',
                  icon: Icons.sensors_rounded,
                  iconColor: AppColors.sky,
                  iconTint: AppColors.skyLight,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Simulación en vivo', style: AppText.title(15)),
                                const SizedBox(height: 2),
                                Text(
                                  'Las vacas se mueven solas cada ${HerdStore.tick.inMilliseconds / 1000} s para probar el rastreo y las alertas.',
                                  style: AppText.body(12.5),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Switch(
                            value: ranch.simulate,
                            onChanged: (v) => store.updateRanch(ranch.copyWith(simulate: v)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          _Mini(value: '${cows.length}', label: 'Collares', color: AppColors.sky),
                          const SizedBox(width: 8),
                          _Mini(value: '$avgBattery%', label: 'Batería prom.', color: AppColors.green),
                          const SizedBox(width: 8),
                          _Mini(
                            value: '$lowBattery',
                            label: 'Batería baja',
                            color: lowBattery > 0 ? AppColors.amber : AppColors.green,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SectionCard(
                  title: 'Datos del rancho',
                  icon: Icons.home_work_rounded,
                  iconColor: AppColors.brown,
                  iconTint: AppColors.hay,
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
                  child: Column(
                    children: [
                      _EditRow(
                        label: 'Nombre',
                        value: ranch.name,
                        onTap: () => _editField('Nombre del rancho', ranch.name, (v) => ranch.copyWith(name: v)),
                      ),
                      _EditRow(
                        label: 'Propietario',
                        value: ranch.owner,
                        onTap: () => _editField('Tu nombre', ranch.owner, (v) => ranch.copyWith(owner: v)),
                      ),
                      _EditRow(
                        label: 'Ubicación',
                        value: ranch.place,
                        onTap: () => _editField('Ubicación', ranch.place, (v) => ranch.copyWith(place: v)),
                      ),
                      _EditRow(
                        label: 'Coordenadas',
                        value: '${ranch.centerLat.toStringAsFixed(4)}, ${ranch.centerLng.toStringAsFixed(4)}',
                        onTap: () => _editCoordinates(ranch),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SectionCard(
                  title: 'Datos de prueba',
                  icon: Icons.science_rounded,
                  iconColor: AppColors.amber,
                  iconTint: AppColors.amberLight,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Todo se guarda solo en este teléfono. Puedes volver a cargar las 10 vacas de ejemplo cuando quieras.',
                        style: AppText.body(13),
                      ),
                      const SizedBox(height: 14),
                      PrimaryButton(
                        label: 'Restablecer vacas de prueba',
                        icon: Icons.restart_alt_rounded,
                        height: 48,
                        color: AppColors.amberLight,
                        foreground: AppColors.amber,
                        onTap: () async {
                          final ok = await confirmDialog(
                            context,
                            title: '¿Restablecer el hato?',
                            message: 'Se borrarán tus cambios y volverán las 10 vacas de prueba.',
                            confirm: 'Restablecer',
                          );
                          if (ok) await store.resetDemo();
                        },
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: TextButton(
                          onPressed: () => store.updateRanch(ranch.copyWith(onboarded: false)),
                          child: Text(
                            'Ver pantalla de bienvenida',
                            style: AppText.label(14, color: AppColors.green, weight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Center(child: Text('Herd Track · demo local · v1.0', style: AppText.label(12))),
                const SizedBox(height: 120),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RanchHero extends StatelessWidget {
  const _RanchHero({required this.ranch, required this.headCount});

  final RanchSettings ranch;
  final int headCount;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: SizedBox(
        height: 200,
        child: Stack(
          children: [
            Positioned.fill(child: FarmScene(palette: ScenePalette.forTime(DateTime.now()))),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.45, 1],
                    colors: [Colors.transparent, Colors.black.withValues(alpha: 0.55)],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 16,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ranch.name,
                          style: AppText.title(21, color: Colors.white, weight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(Icons.location_on_rounded, size: 14, color: Colors.white70),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                '${ranch.place} · ${ranch.owner}',
                                style: AppText.label(12.5, color: Colors.white70),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
                    child: Text(
                      '$headCount cabezas',
                      style: AppText.label(12.5, color: AppColors.ink, weight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text, this.color = AppColors.inkSoft});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text, style: AppText.label(13, color: color)),
        ),
      ],
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini({required this.value, required this.label, required this.color});

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(16)),
        child: Column(
          children: [
            Text(
              value,
              style: AppText.title(18, color: color, weight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(label, style: AppText.label(11)),
          ],
        ),
      ),
    );
  }
}

class _EditRow extends StatelessWidget {
  const _EditRow({required this.label, required this.value, this.onTap});

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.98,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            SizedBox(width: 104, child: Text(label, style: AppText.label(13))),
            Expanded(
              child: Text(
                value,
                style: AppText.body(14.5, color: AppColors.ink, weight: FontWeight.w600),
              ),
            ),
            if (onTap != null) const Icon(Icons.edit_rounded, size: 17, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

class _TextDialog extends StatefulWidget {
  const _TextDialog({required this.title, required this.initial});

  final String title;
  final String initial;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _c,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancelar', style: AppText.label(15, color: AppColors.inkSoft)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.green,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onPressed: () => Navigator.pop(context, _c.text),
          child: Text(
            'Guardar',
            style: AppText.label(15, color: Colors.white, weight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
