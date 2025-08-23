#include <stdio.h>
#include "utils.h"

__attribute__((export_name("serene.core/compile")))
int compile(void){
  printf("here\n");
  return 0;
}

int main(void){ compile(); return 0; }
