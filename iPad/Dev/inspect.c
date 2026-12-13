#include <libimobiledevice/installation_proxy.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
int main(int argc,char **argv){
idevice_t d;instproxy_client_t c;plist_t a;
const char *ids[]={"fr.taoeffects.yoru.air2","fr.taoeffects.yoru.air2.dev",NULL};
if(idevice_new(&d,argc==2 ? argv[1]:NULL)||instproxy_client_start_service(d,&c,"YoruCheck")||instproxy_lookup(c,ids,NULL,&a))return 1;
for(int n=0;ids[n];n++){
plist_t app=plist_dict_get_item(a,ids[n]);if(!app)continue;
printf("%s\n",ids[n]);
const char *keys[]={"ApplicationType","Container","CFBundleShortVersionString","Path","IsContainerized","UIFileSharingEnabled","CFBundleVersion",NULL};
for(int i=0;keys[i];i++){
plist_t v=plist_dict_get_item(app,keys[i]);if(!v){printf("%s absent\n",keys[i]);continue;}
if(plist_get_node_type(v)==PLIST_STRING){char *s=NULL;plist_get_string_val(v,&s);if(s){printf("%s %s\n",keys[i],!strcmp(keys[i],"Path")?"Yoru.app":(!strcmp(keys[i],"Container")?"present":s));free(s);}}
if(plist_get_node_type(v)==PLIST_BOOLEAN){uint8_t b;plist_get_bool_val(v,&b);printf("%s %d\n",keys[i],b);}
}}
return 0;}
