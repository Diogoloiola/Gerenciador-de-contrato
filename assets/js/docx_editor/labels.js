import { CHROME_GROUPS, chromeSlotId } from "@docx-editor.dev/core/editor"
import ptBR from "@docx-editor.dev/i18n/pt-BR"

const FALLBACK_LABELS = {
  "file.exportMarkdown": "Exportar Markdown", "file.exportPdf": "Exportar PDF",
  "insert.textBox": "Caixa de texto", "insert.chart": "Gráfico",
  "insert.pageBreak": "Quebra de página", "insert.toc": "Sumário",
  "insert.bookmark": "Marcador", "insert.goToBookmark": "Ir para marcador",
  "review.simpleMarkup": "Marcação simples", "review.allMarkup": "Todas as marcações",
  "review.noMarkup": "Sem marcação", "review.original": "Original",
  "review.previousChange": "Alteração anterior", "review.nextChange": "Próxima alteração",
  "review.acceptAllChanges": "Aceitar todas", "review.rejectAllChanges": "Rejeitar todas",
}

const slotDefinitions = new Map()
for (const group of CHROME_GROUPS) {
  for (const control of group.controls) slotDefinitions.set(chromeSlotId(group, control), control)
}

export function translate(key, fallback = key) {
  if (!key) return fallback
  const value = key.split(".").reduce((current, part) => current?.[part], ptBR)
  return typeof value === "string" ? value : fallback
}

export function labelForSlot(slot) {
  const control = slotDefinitions.get(slot)
  return translate(control?.labelKey, FALLBACK_LABELS[slot] || slot)
}
