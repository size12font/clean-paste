/** A small browser demo of common Markdown cleanup, not the Mac clipboard engine. */
export function cleanText(input) {
  let fence = null;
  let previousBlank = false;
  const output = [];

  for (const line of input.replace(/\r\n?/g, '\n').split('\n')) {
    const fenceMatch = line.match(/^ {0,3}(`{3,}|~{3,})(.*)$/);
    if (fence) {
      if (fenceMatch && fenceMatch[1][0] === fence.char && fenceMatch[1].length >= fence.length && !fenceMatch[2].trim()) {
        fence = null;
      } else {
        output.push(line);
      }
      previousBlank = false;
      continue;
    }
    if (fenceMatch) {
      fence = { char: fenceMatch[1][0], length: fenceMatch[1].length };
      previousBlank = false;
      continue;
    }
    // Preserve code indentation, punctuation, and intentional blank lines.
    if (/^( {4}|\t)/.test(line)) {
      output.push(line);
      previousBlank = false;
      continue;
    }
    if (!line.trim()) {
      if (!previousBlank && output.length) output.push('');
      previousBlank = true;
      continue;
    }
    previousBlank = false;
    const text = line.replace(/\u00a0/g, ' ')
      .replace(/^ {0,3}#{1,6}\s+(.+?)(?:\s+#+)?\s*$/, '$1')
      .replace(/^(\s*)>\s?/, '$1')
      .replace(/[ \t]+$/, '');
    // Clean around inline code, never inside it. No reserved placeholder tokens.
    let position = 0;
    let cleaned = '';
    for (const match of text.matchAll(/(`+)(.+?)\1/g)) {
      cleaned += cleanInline(text.slice(position, match.index)) + match[2];
      position = match.index + match[0].length;
    }
    output.push(cleaned + cleanInline(text.slice(position)));
  }
  if (previousBlank) output.pop();
  return output.join('\n');
}

function cleanInline(text) {
  return text
    .replace(/!?\[([^\]]*)\]\((https?:\/\/(?:[^\s()]|\([^()\s]*\))+)\)/g, (_, label, url) => label && label !== url ? `${label} (${url})` : url)
    .replace(/\*\*(?=\S)(.+?\S|\S)\*\*/g, '$1')
    .replace(/(^|[\s([\{])__(?=\S)(.+?\S|\S)__(?=$|[\s.,!?;:)\]}])/g, '$1$2')
    .replace(/(^|[\s([\{])\*(?=\S)([^*\n]+?\S|\S)\*(?=$|[\s.,!?;:)\]}])/g, '$1$2')
    .replace(/(^|[\s([\{])_(?=\S)([^_\n]+?\S|\S)_(?=$|[\s.,!?;:)\]}])/g, '$1$2');
}
