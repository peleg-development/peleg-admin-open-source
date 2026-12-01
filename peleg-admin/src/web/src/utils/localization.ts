export type TranslationMap = Record<string, string>;

const SKIP_TAGS = new Set(['SCRIPT', 'STYLE', 'NOSCRIPT']);
const TRANSLATABLE_ATTRIBUTES = ['placeholder', 'title', 'aria-label', 'alt', 'value'] as const;
const BUTTON_INPUT_TYPES = new Set(['button', 'submit', 'reset']);
const SEARCH_PLACEHOLDER_PATTERN = /\bsearch\b/i;

const hasOwn = Object.prototype.hasOwnProperty;
const originalTextNodes = new WeakMap<Text, string>();
const originalAttributes = new WeakMap<Element, Partial<Record<(typeof TRANSLATABLE_ATTRIBUTES)[number], string>>>();

const trimOrEmpty = (value: string): string => value.trim();

const resolveTranslatedValue = (raw: string, translations: TranslationMap): string => {
  const trimmed = trimOrEmpty(raw);
  if (!trimmed || !hasOwn.call(translations, trimmed)) {
    return raw;
  }

  const translated = translations[trimmed];
  if (!translated || translated === trimmed) {
    return raw;
  }

  const start = raw.indexOf(trimmed);
  if (start < 0) {
    return translated;
  }

  const end = start + trimmed.length;
  return `${raw.slice(0, start)}${translated}${raw.slice(end)}`;
};

/**
 * Determines whether a text node should be excluded from translation.
 * Skips script/style tags and any element (or ancestor) marked with
 * `data-no-translate`, which protects React-managed dynamic values
 * from being reverted by the cached-original mechanism.
 */
const shouldSkipTextNode = (node: Node): boolean => {
  const parent = node.parentElement;
  if (!parent) {
    return true;
  }

  if (SKIP_TAGS.has(parent.tagName)) {
    return true;
  }

  if (parent.closest('[data-no-translate]')) {
    return true;
  }

  return false;
};

const translateTextNodes = (root: ParentNode, translations: TranslationMap): void => {
  const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
  let current = walker.nextNode() as Text | null;

  while (current) {
    const currentValue = current.nodeValue ?? '';
    if (!shouldSkipTextNode(current) && trimOrEmpty(currentValue) !== '') {
      const baseValue = originalTextNodes.get(current) ?? currentValue;
      if (!originalTextNodes.has(current)) {
        originalTextNodes.set(current, baseValue);
      }

      const nextValue = resolveTranslatedValue(baseValue, translations);
      if (nextValue !== currentValue) {
        current.nodeValue = nextValue;
      }
    }
    current = walker.nextNode() as Text | null;
  }
};

const translateAttributes = (root: ParentNode, translations: TranslationMap): void => {
  const walker = document.createTreeWalker(root, NodeFilter.SHOW_ELEMENT);
  let current = walker.nextNode() as Element | null;

  while (current) {
    const baseAttributes = originalAttributes.get(current) ?? {};

    for (const attributeName of TRANSLATABLE_ATTRIBUTES) {
      const raw = current.getAttribute(attributeName);
      if (!raw || trimOrEmpty(raw) === '') {
        continue;
      }

      if (
        attributeName === 'value' &&
        current instanceof HTMLInputElement &&
        !BUTTON_INPUT_TYPES.has(current.type)
      ) {
        continue;
      }

      const baseValue = baseAttributes[attributeName] ?? raw;
      if (baseAttributes[attributeName] === undefined) {
        baseAttributes[attributeName] = baseValue;
      }

      if (attributeName === 'placeholder' && SEARCH_PLACEHOLDER_PATTERN.test(baseValue)) {
        current.setAttribute('data-search-input', 'true');
      }

      const translated = resolveTranslatedValue(baseValue, translations);
      if (translated !== raw) {
        current.setAttribute(attributeName, translated);
      }
    }

    if (originalAttributes.get(current) !== baseAttributes) {
      originalAttributes.set(current, baseAttributes);
    }

    current = walker.nextNode() as Element | null;
  }
};

export const isTranslationMap = (value: unknown): value is TranslationMap => {
  if (!value || typeof value !== 'object' || Array.isArray(value)) {
    return false;
  }

  for (const entryValue of Object.values(value as Record<string, unknown>)) {
    if (typeof entryValue !== 'string') {
      return false;
    }
  }

  return true;
};

export const applyTranslations = (root: ParentNode, translations: TranslationMap): void => {
  if (!root || Object.keys(translations).length === 0) {
    return;
  }

  translateTextNodes(root, translations);
  translateAttributes(root, translations);
};
