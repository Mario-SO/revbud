#include <tree_sitter/api.h>
#include <stdio.h>
#include <stdlib.h>
#include <dlfcn.h>
int main(int argc,char **argv){
 void *h=dlopen(argv[1],RTLD_NOW);
 if(!h){puts(dlerror());return 2;}
 const TSLanguage *(*fn)(void)=dlsym(h,argv[2]);
 if(!fn){puts(dlerror());return 3;}
 TSParser *p=ts_parser_new();
 if(!ts_parser_set_language(p,fn()))return 4;
 char buf[100000];size_t n=fread(buf,1,sizeof buf,stdin);
 uint32_t pos=0; TSQueryError err=0;
 TSQuery *q=ts_query_new(fn(),buf,n,&pos,&err);
 printf("%s %zu bytes, %d patterns, error %d at %d\n",argv[2],n,q?ts_query_pattern_count(q):0,err,pos);
 return q?0:1;
}
