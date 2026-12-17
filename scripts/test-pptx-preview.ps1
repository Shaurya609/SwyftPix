@'
from pathlib import Path
from zipfile import ZipFile
p=next(Path('modules').rglob('SwyftPixPptxPreviewModule.kt'))
s=p.read_text()
body=s[s.index('  private data class SlideSize'):s.rfind('}')]
i=body.index('  private fun setOrientation');j=body.index('  private fun buildHtml')
body=(body[:i]+body[j:]).replace('Xml.newPullParser()', 'org.kxml2.io.KXmlParser()')
body=body.replace('Base64.encodeToString(zip.getInputStream(entry).readBytes(), Base64.NO_WRAP)','java.util.Base64.getEncoder().encodeToString(zip.getInputStream(entry).readBytes())')
tmp=Path('.expo/preview-check');tmp.mkdir(parents=True,exist_ok=True)
(tmp/'PreviewCheck.kt').write_text('import java.util.zip.ZipFile\nimport org.xmlpull.v1.XmlPullParser\nclass PreviewCheck {\n'+body+'''
  fun check(args: Array<String>) {
    val h = ZipFile(args[0]).use { buildHtml(it) }
    check(h.indexOf("SECOND") in 0 until h.indexOf("FIRST")) { "presentation.xml relationships not honored" }
    check(h.indexOf("data:image/png") in 0 until h.indexOf("SECOND")) { "graphic z-order not honored" }
    check(h.count { it == '<' } > 10)
    val malformed = runCatching { ZipFile(args[1]).use { buildHtml(it) } }
    check(malformed.isFailure) { "DOCTYPE was not rejected" }
    println("PASS slide order, mixed picture/text layering, malformed external XML rejection")
  }
}
fun main(args: Array<String>) = PreviewCheck().check(args)
''',encoding='utf-8')
xmlns='xmlns:p="urn:test:p" xmlns:a="urn:test:a" xmlns:r="urn:test/relationships"'
pres=f'<p:presentation {xmlns}><p:sldIdLst><p:sldId id="256" r:id="B"/><p:sldId id="257" r:id="A"/></p:sldIdLst><p:sldSz cx="12192000" cy="6858000"/></p:presentation>'
bounds='<a:xfrm><a:off x="0" y="0"/><a:ext cx="900000" cy="900000"/></a:xfrm>'
def slide(word, pic=False):
    return f'<p:sld {xmlns}><p:spTree>'+((f'<p:pic><p:spPr>{bounds}</p:spPr><a:blip r:embed="P"/></p:pic>') if pic else '')+f'<p:sp><p:spPr>{bounds}</p:spPr><a:t>{word}</a:t></p:sp></p:spTree></p:sld>'
for basename,m in [('slides.pptx',pres),('doctype.pptx','<!DOCTYPE p:presentation SYSTEM "urn:external">'+pres)]:
    with ZipFile(tmp/basename,'w') as z:
        z.writestr('ppt/presentation.xml',m)
        z.writestr('ppt/_rels/presentation.xml.rels','<Relationships><Relationship Target="slides/slide2.xml" Id="B"/><Relationship Id="A" Target="/ppt/slides/slide1.xml"/></Relationships>')
        z.writestr('ppt/slides/slide1.xml',slide('FIRST'))
        z.writestr('ppt/slides/slide2.xml',slide('SECOND',True))
        z.writestr('ppt/slides/_rels/slide2.xml.rels','<Relationships><Relationship Target="../media/image.png" Id="P"/></Relationships>')
        z.writestr('ppt/media/image.png',bytes.fromhex('89504e470d0a1a0a'))

'@ | python -
if($LASTEXITCODE){exit $LASTEXITCODE}
if (-not $env:GRADLE_USER_HOME) { $env:GRADLE_USER_HOME = Join-Path $HOME '.gradle' }
$c=Join-Path $env:GRADLE_USER_HOME 'caches/modules-2/files-2.1'
function Jar($group,$module,$ver){ (Get-ChildItem (Join-Path $c "$group/$module/$ver") -Recurse -Filter '*.jar' | Select-Object -First 1).FullName }
$std=Jar 'org.jetbrains.kotlin' 'kotlin-stdlib' '2.1.20'
$xml=Jar 'net.sf.kxml' 'kxml2' '2.3.0'
$cp=@($std,(Jar 'org.jetbrains.kotlin' 'kotlin-compiler-embeddable' '2.1.20'),(Jar 'org.jetbrains.kotlin' 'kotlin-script-runtime' '*'),(Jar 'org.jetbrains.kotlin' 'kotlin-daemon-embeddable' '2.1.20'),(Jar 'org.jetbrains.kotlinx' 'kotlinx-coroutines-core-jvm' '*'),(Jar 'org.jetbrains.intellij.deps' 'trove4j' '*'),(Jar 'org.jetbrains' 'annotations' '*')) -join ';'
java -cp $cp org.jetbrains.kotlin.cli.jvm.K2JVMCompiler -no-stdlib -no-reflect -classpath "$std;$xml" -d .expo/preview-check/out.jar .expo/preview-check/PreviewCheck.kt
if($LASTEXITCODE){exit $LASTEXITCODE}
java -cp "$std;$xml;.expo/preview-check/out.jar" PreviewCheckKt .expo/preview-check/slides.pptx .expo/preview-check/doctype.pptx
