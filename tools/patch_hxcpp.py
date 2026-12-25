#!/usr/bin/env python3
import re, sys
path = sys.argv[1]
src = open(path, newline='').read()
pat = re.compile(r'for\(HaxeFinalizerMap::iterator i=sHaxeFinalizerMap\.begin\(\);(?:(?!for\().)*?;\s*\)'
                 r'(?:(?!for\().)*?sHaxeFinalizerMap\.erase\(i\);(?:(?!for\().)*?(?=\s*MEM_STAMP\(hx::tFinalizers\);)', re.S)
new = '''{
      std::vector<std::pair<hx::Object *, HaxeFinalizerMap::mapped_type> > dead;
      for(HaxeFinalizerMap::iterator i=sHaxeFinalizerMap.begin(); i!=sHaxeFinalizerMap.end(); )
      {
         if (((unsigned char *)i->first)[HX_ENDIAN_MARK_ID_BYTE] != gByteMarkID)
         {
            dead.push_back(std::make_pair(i->first, i->second));
            i = sHaxeFinalizerMap.erase(i);
         }
         else
            ++i;
      }
      for(size_t k=0; k<dead.size(); k++)
      {
         finalizerCount++;
         (*dead[k].second)(dead[k].first);
      }
   }'''
n = len(pat.findall(src))
if n != 1:
    sys.exit('ERRO: trecho achado %d vezes; nada alterado' % n)
if '--apply' in sys.argv:
    out = '#include <vector>\n' + pat.sub(lambda m: new, src)
    open(path, 'w', newline='').write(out)
    print('aplicado')
else:
    print('teste ok (use --apply)')
