import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/widgets/dialog.dart';
import 'package:flutter_hbb/desktop/pages/deksor_home.dart';
import 'package:flutter_hbb/desktop/widgets/deksor_gate.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/server_model.dart';
import 'package:provider/provider.dart';

const Color _ink = Color(0xFF160F0E);
const Color _gold = Color(0xFFFFC23D);
const Color _goldText = Color(0xFF2E1E02);
const Color _okGreen = Color(0xFF22C55E);
const Color _saveGreen = Color(0xFF16A34A);
const Color _neutral = Color(0xFFE7E0DB);
const Color _neutralText = Color(0xFF3B302D);

TextStyle _t(double size,
    {Color color = _ink, FontWeight weight = FontWeight.w600}) {
  return TextStyle(
    fontFamilyFallback: kDeksorTextFallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
  );
}

class DeksorPasswordCard extends StatefulWidget {
  final Widget passwordBoard;

  const DeksorPasswordCard({Key? key, required this.passwordBoard})
      : super(key: key);

  @override
  State<DeksorPasswordCard> createState() => _DeksorPasswordCardState();
}

class _DeksorPasswordCardState extends State<DeksorPasswordCard> {
  bool _permSet = false;

  @override
  void initState() {
    super.initState();
    gFFI.serverModel.addListener(_refresh);
    _refresh();
  }

  @override
  void dispose() {
    gFFI.serverModel.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _refresh() async {
    final v = (await bind.mainGetCommon(key: "permanent-password-set")) ==
        "true";
    if (mounted && v != _permSet) setState(() => _permSet = v);
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: gFFI.serverModel,
      child: Consumer<ServerModel>(builder: (context, model, _) {
        final fixed = _permSet &&
            model.verificationMethod == kUsePermanentPassword &&
            model.approveMode == 'password';
        final canEdit =
            !bind.isDisableSettings() && !isChangePermanentPasswordDisabled();
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Material(
              color: _ink,
              shape: deksorCut(14),
              clipBehavior: Clip.antiAlias,
              child: Theme(
                data: MyTheme.darkTheme,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 16, right: 4),
                      child: Icon(
                          fixed ? Icons.verified_user_rounded : Icons.shield_rounded,
                          color: fixed ? _okGreen : _gold,
                          size: 20),
                    ),
                    Expanded(
                        child: fixed ? _fixedView() : widget.passwordBoard),
                  ],
                ),
              ),
            ),
            if (canEdit) ...[
              const SizedBox(height: 8),
              fixed
                  ? Row(children: [
                      Expanded(
                        child: DeksorButton(
                          label: 'เปลี่ยนรหัสถาวร',
                          icon: Icons.key_rounded,
                          color: _gold,
                          textColor: _goldText,
                          onTap: () => _withUnlock(_showSetDialog),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DeksorButton(
                          label: 'กลับไปแบบเดิม',
                          icon: Icons.undo_rounded,
                          color: _neutral,
                          textColor: _neutralText,
                          onTap: () => _withUnlock(_confirmRevert),
                        ),
                      ),
                    ])
                  : DeksorButton(
                      label: 'ตั้งรหัสถาวร · มือถือกดเข้าได้ทันที',
                      icon: Icons.key_rounded,
                      color: _gold,
                      textColor: _goldText,
                      onTap: () => _withUnlock(_showSetDialog),
                    ),
            ],
          ],
        );
      }),
    );
  }

  Widget _fixedView() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('รหัสถาวร',
              style: _t(13, color: Colors.white.withOpacity(0.55))),
          const SizedBox(height: 4),
          Row(children: [
            const Icon(Icons.check_circle_rounded, color: _okGreen, size: 18),
            const SizedBox(width: 6),
            Flexible(
              child: Text('ตั้งแล้ว · เข้าได้ด้วยรหัส ไม่ต้องกดยอมรับ',
                  overflow: TextOverflow.ellipsis,
                  style: _t(15, color: Colors.white, weight: FontWeight.w700)),
            ),
          ]),
        ],
      ),
    );
  }

  Future<void> _withUnlock(void Function() next) async {
    if (!bind.mainIsInstalled()) {
      next();
      return;
    }
    final unlockPin = bind.mainGetUnlockPin();
    if (unlockPin.isEmpty || isUnlockPinDisabled()) {
      if (await callMainCheckSuperUserPermission()) next();
    } else {
      checkUnlockPinDialog(unlockPin, next);
    }
  }

  void _showSetDialog() {
    final p0 = TextEditingController();
    final p1 = TextEditingController();
    var err0 = '';
    var err1 = '';
    var show = false;
    var busy = false;
    final maxLength = bind.mainMaxEncryptLen();

    gFFI.dialogManager.show((setState, close, context) {
      submit() async {
        if (busy) return;
        final pass = p0.text.trim();
        final strong = pass.length >= 8 &&
            RegExp(r'[0-9]').hasMatch(pass) &&
            RegExp(r'\p{L}', unicode: true).hasMatch(pass);
        if (!strong) {
          setState(() => err0 = 'ต้องยาว 8 ตัวขึ้นไป มีทั้งตัวอักษรและตัวเลข');
          return;
        }
        if (p1.text.trim() != pass) {
          setState(() => err1 = 'พิมพ์ไม่ตรงกับช่องแรก');
          return;
        }
        setState(() => busy = true);
        final ok =
            await bind.mainSetPermanentPasswordWithResult(password: pass);
        if (!ok) {
          setState(() {
            busy = false;
            err0 = 'บันทึกไม่สำเร็จ ลองอีกครั้ง';
          });
          return;
        }
        await gFFI.serverModel.setVerificationMethod(kUsePermanentPassword);
        await gFFI.serverModel.setApproveMode('password');
        close();
        await _refresh();
        showToast('ตั้งรหัสถาวรแล้ว');
      }

      InputDecoration deco(String label, String err) => InputDecoration(
            labelText: label,
            errorText: err.isNotEmpty ? err : null,
            counterText: '',
          );

      return CustomAlertDialog(
        title: Row(children: [
          const Icon(Icons.key_rounded, color: _gold),
          const SizedBox(width: 10),
          Text('ตั้งรหัสถาวร', style: _t(20, weight: FontWeight.w800)),
        ]),
        content: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ตั้งครั้งเดียว มือถือกดเข้าได้ตลอด ไม่ต้องมีคนกดยอมรับ',
                  style: _t(14, color: const Color(0xFF6B5F5B))),
              const SizedBox(height: 14),
              TextField(
                controller: p0,
                autofocus: true,
                obscureText: !show,
                maxLength: maxLength,
                decoration: deco('รหัสใหม่ (8 ตัวขึ้นไป ตัวอักษร+ตัวเลข)', err0),
                onChanged: (_) => setState(() => err0 = ''),
                onSubmitted: (_) => submit(),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: p1,
                obscureText: !show,
                maxLength: maxLength,
                decoration: deco('พิมพ์รหัสซ้ำอีกครั้ง', err1),
                onChanged: (_) => setState(() => err1 = ''),
                onSubmitted: (_) => submit(),
              ),
              const SizedBox(height: 4),
              InkWell(
                onTap: () => setState(() => show = !show),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(
                        show
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                        size: 18,
                        color: const Color(0xFF6B5F5B)),
                    const SizedBox(width: 6),
                    Text(show ? 'ซ่อนรหัส' : 'แสดงรหัส',
                        style: _t(14, color: const Color(0xFF6B5F5B))),
                  ]),
                ),
              ),
            ],
          ),
        ),
        actions: [
          SizedBox(
            width: 120,
            child: DeksorButton(
              label: 'ยกเลิก',
              icon: Icons.close_rounded,
              color: _neutral,
              textColor: _neutralText,
              onTap: close,
            ),
          ),
          SizedBox(
            width: 150,
            child: DeksorButton(
              label: busy ? 'กำลังบันทึก…' : 'บันทึก',
              icon: Icons.check_rounded,
              color: _saveGreen,
              textColor: Colors.white,
              onTap: submit,
            ),
          ),
        ],
        onSubmit: submit,
        onCancel: close,
      );
    });
  }

  void _confirmRevert() {
    gFFI.dialogManager.show((setState, close, context) {
      submit() async {
        await gFFI.serverModel.setVerificationMethod(kUseBothPasswords);
        await gFFI.serverModel.setApproveMode(defaultOptionApproveMode);
        close();
        showToast('กลับไปแบบเดิมแล้ว');
      }

      return CustomAlertDialog(
        title: Row(children: [
          const Icon(Icons.undo_rounded, color: _neutralText),
          const SizedBox(width: 10),
          Text('กลับไปแบบเดิม?', style: _t(20, weight: FontWeight.w800)),
        ]),
        content: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 420),
          child: Text(
            'ใช้รหัสครั้งเดียวได้อีก และเครื่องนี้จะเด้งให้กดยอมรับเหมือนเดิม\nรหัสถาวรยังใช้ได้อยู่',
            style: _t(15, color: _neutralText, weight: FontWeight.w500),
          ),
        ),
        actions: [
          SizedBox(
            width: 120,
            child: DeksorButton(
              label: 'ยกเลิก',
              icon: Icons.close_rounded,
              color: _neutral,
              textColor: _neutralText,
              onTap: close,
            ),
          ),
          SizedBox(
            width: 170,
            child: DeksorButton(
              label: 'ใช่ กลับไปแบบเดิม',
              icon: Icons.undo_rounded,
              color: _ink,
              textColor: Colors.white,
              onTap: submit,
            ),
          ),
        ],
        onSubmit: submit,
        onCancel: close,
      );
    });
  }
}
