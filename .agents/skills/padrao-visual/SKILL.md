---
name: padrao-visual
description: Use whenever creating or editing any widget, dialog, or visual component in the Nous project.
---

# Padrão Visual e Componentes (Cheatsheet)

Cheatsheet de widgets, cores e snippets prontos para uso. Teoria completa em `docs/design-system.md`.

---

## 1. Cores e Textos

- **Proibido cor fixa:** Nunca use `Colors.white`, `Colors.black`, `Colors.blue`.
- **Cores permitidas:** `Colors.transparent` e `theme.dangerColor` (ações destrutivas / saldo negativo).
- **Opacidade:** `theme.backgroundColor.withValues(alpha: 0.4)`. Nunca `.withOpacity()`.
- **Texto:** `theme.textColor` (títulos, valores) e `theme.secondaryTextColor` (rótulos, descrições).

---

## 2. Snippets Rápidos dos Componentes Principais

### Bloco / Card Padrão
```dart
BoxDecoration(
  color: theme.backgroundColor.withValues(alpha: 0.4),
  borderRadius: BorderRadius.circular(12),
  border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
)
```

### Diálogo Centralizado com Scroll
Nunca use Bottom Sheet. Use sempre `showDialog` com altura máxima delimitada a 90%:
```dart
showDialog<void>(
  context: context,
  builder: (dialogCtx) => Dialog(
    backgroundColor: theme.cardBackgroundColor,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 500,
        maxHeight: MediaQuery.sizeOf(dialogCtx).height * 0.90,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [...],
          ),
        ),
      ),
    ),
  ),
);
```

### Confirmação Destrutiva (Exclusão / Cancelamento)
Rótulo em `theme.dangerColor` + `AlertDialog` com confirmação:
```dart
final confirmou = await showDialog<bool>(
  context: context,
  builder: (ctx) => AlertDialog(
    backgroundColor: theme.cardBackgroundColor,
    title: Text('Confirmar exclusão', style: theme.getTextStyle(color: theme.textColor)),
    content: Text('Esta ação não pode ser desfeita.', style: theme.getTextStyle(color: theme.secondaryTextColor)),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(ctx, false),
        child: Text('Cancelar', style: theme.getTextStyle(color: theme.secondaryTextColor)),
      ),
      TextButton(
        onPressed: () => Navigator.pop(ctx, true),
        child: Text('Excluir', style: theme.getTextStyle(color: theme.dangerColor, fontWeight: FontWeight.bold)),
      ),
    ],
  ),
);
```

### Componentes Prontos Obrigatórios (`lib/src/core/widgets/`)
**Proibido reinventar** wrappers manuais de hover, diálogos, campos de texto, switches ou estados vazios. Importe sempre de `package:nous/src/core/widgets/...`:
- **Card / Bloco com Hover:** `CardHoverNous(theme: theme, onTap: ..., child: ...)` (e `LinhaHoverNous` quando precisar do estado `bool hover` no builder). Nunca use `Material` + `InkWell` com `textColor` no fundo; o hover oficial é `AnimatedContainer` (`140 ms`), fundo `theme.borderColor.withValues(alpha: 0.18)` e borda `theme.textColor` (`width: 1.0`).
- **Diálogo Centralizado Padrão:** `DialogPadraoNous(theme: theme, child: ...)` (já aplica `cardBackgroundColor`, `borderRadius: 16`, `maxWidth: 500`, `maxHeight: 0.90` e `SingleChildScrollView`).
- **Lista Vazia:** `EstadoVazioContainer(theme: theme, mensagem: 'Nenhum registro encontrado.')`
- **Campo de Texto:** `ThemedTextField(...)`
- **Interruptor:** `ThemedSwitch(theme: theme, value: ativo, onChanged: (v) => ...)` (nunca `Switch` nativo).
- **Texto Longo / Marquee:** `TextoRolante(texto: item.nome, style: ..., textAlign: TextAlign.start)` apenas em cabeçalhos ou cards estáticos fora de listas roláveis; em `ListView`/`GridView` dinâmicas use `Text(..., maxLines: 1, overflow: TextOverflow.ellipsis)` para evitar flickering (`.agents/rules/contrato_rede_local_first.md`).
- **Itens Reordenáveis:** Sempre `LongPressDraggable` com `ValueKey('id_${item.id}')`, **nunca `GlobalKey`**.
- **Auditoria rápida:** Rode `powershell -ExecutionPolicy Bypass -File scripts/verificar_padrao_visual.ps1` antes de concluir alterações de UI.
