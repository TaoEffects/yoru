#include <libimobiledevice/house_arrest.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
int main(int argc,char **argv){
  idevice_t d;house_arrest_client_t client;afc_client_t afc;plist_t reply=NULL;
  if(argc<2 || idevice_new(&d,argv[1]) || house_arrest_client_start_service(d,&client,"YoruDev"))return 1;
  if(house_arrest_send_command(client,"VendDocuments","fr.taoeffects.yoru.air2") || house_arrest_get_result(client,&reply)||!reply)return 2;
  char *err=NULL;plist_get_string_val(plist_dict_get_item(reply,"Error"),&err);
  if(err){fprintf(stderr,"Yoru Documents: %s\n",err);return 3;}
  if(afc_client_new_from_house_arrest_client(client,&afc))return 4;
  char **list=NULL;
  if(afc_read_directory(afc,"/Documents",&list)) return 5;
  afc_dictionary_free(list);
  puts("Documents Yoru accessible");
  if(argc==2)return 0;
  if(argc!=4 || strspn(argv[3],"0123456789.-")!=strlen(argv[3]) || strlen(argv[3])>30)return 6;
  char final[128],tmp[128];
  snprintf(final,sizeof final,"/Documents/Yoru-%s.deb",argv[3]);
  snprintf(tmp,sizeof tmp,"/Documents/.Yoru-%08x.partial",arc4random());
  char **info=NULL;
  if(afc_get_file_info(afc,final,&info)!=AFC_E_OBJECT_NOT_FOUND){fprintf(stderr,"Destination déjà présente ou indisponible.\n");return 7;}
  FILE *in=fopen(argv[2],"rb");
  if(!in)return 8;
  uint64_t fp;
  if(afc_file_open(afc,tmp,AFC_FOPEN_WRONLY,&fp))return 9;
  size_t n;uint32_t count;char buf[65536],check[65536];
  while((n=fread(buf,1,sizeof buf,in))) {
    if(afc_file_write(afc,fp,buf,n,&count)||count!=n)goto fail;
  }
  if(ferror(in))goto fail;
  afc_file_close(afc,fp);
  if(afc_file_open(afc,tmp,AFC_FOPEN_RDONLY,&fp))goto clean;
  rewind(in);
  while((n=fread(buf,1,sizeof buf,in))){
    if(afc_file_read(afc,fp,check,n,&count)||count!=n||memcmp(check,buf,n))goto fail;
  }
  if(ferror(in))goto fail;
  afc_file_close(afc,fp);
  if(afc_rename_path(afc,tmp,final))goto clean;
  printf("Copié et relu dans Yoru : %s. Ouvrir dans Sileo pour confirmer.\n",final);
  return 0;
fail:
  afc_file_close(afc,fp);
clean:
  afc_remove_path(afc,tmp);
  return 10;
}
