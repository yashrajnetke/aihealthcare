import 'package:flutter/material.dart';
import 'dashboard_theme.dart';
import 'dashboard_motion_icon.dart';

class ExploreService {
  const ExploreService(this.id, this.icon, this.title, this.description, this.onTap);
  final String id, title, description;
  final IconData icon;
  final VoidCallback onTap;

  bool matches(String query) {
    final words = query.trim().toLowerCase().split(RegExp(r'\s+'));
    final text = '$title $description'.toLowerCase();
    return words.every(text.contains);
  }
}

class ExploreDashboard extends StatefulWidget {
  const ExploreDashboard({super.key, required this.onEmergency, required this.blood,
    required this.hospital, required this.everyday});
  final VoidCallback onEmergency;
  final List<ExploreService> blood, hospital, everyday;
  @override State<ExploreDashboard> createState() => _ExploreDashboardState();
}

class _ExploreDashboardState extends State<ExploreDashboard> {
  final search = TextEditingController();
  String query = '';
  @override void dispose() { search.dispose(); super.dispose(); }

  Widget section(BuildContext context, String title, List<ExploreService> services, {String? featured}) {
    final visible = services.where((s)=>s.matches(query)).toList();
    if (visible.isEmpty) return const SizedBox.shrink();
    final featuredItems = visible.where((s)=>s.id==featured);
    final rest = visible.where((s)=>s.id!=featured).toList();
    final t = Theme.of(context).textTheme;
    return Padding(padding:const EdgeInsets.only(top:22),child:Column(
      crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Text(title,style:t.titleLarge),
        const SizedBox(height:12),
        for (final s in featuredItems) ...[
          _ServiceTile(service:s,featured:true,dark:s.id=='ai'),
          const SizedBox(height:12),
        ],
        LayoutBuilder(builder:(context,limits){
          final scale=MediaQuery.textScalerOf(context).scale(14);
          final columns=scale>18 || limits.maxWidth<270 ? 1 : limits.maxWidth>=760 ? 3 : 2;
          return Column(children:[
            for(var i=0;i<rest.length;i+=columns)
              Padding(padding:const EdgeInsets.only(bottom:12),child:IntrinsicHeight(child:Row(
                crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                  for(var j=0;j<columns;j++) ...[
                    if(j>0) const SizedBox(width:12),
                    Expanded(child:i+j<rest.length ? _ServiceTile(service:rest[i+j]) : const SizedBox.shrink()),
                  ],
                ]))),
          ]);
        }),
      ]));
  }

  @override Widget build(BuildContext context) {
    final theme=dashboardTheme(Theme.of(context));
    return Theme(data:theme,child:Builder(builder:(context){
      final c=theme.colorScheme,t=theme.textTheme;
      final hasMatches=[...widget.blood,...widget.hospital,...widget.everyday].any((s)=>s.matches(query));
      return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Text('Discover healthcare services for your needs.',style:t.bodyMedium?.copyWith(color:c.onSurfaceVariant)),
        const SizedBox(height:14),
        TextField(key:const ValueKey('explore-search'),controller:search,
          maxLength:100, textInputAction:TextInputAction.search,
          onChanged:(v)=>setState(()=>query=v),
          decoration:InputDecoration(
            counterText:'', labelText:'Search healthcare services',
            prefixIcon:const Icon(Icons.search),
            suffixIcon:query.isEmpty?null:IconButton(tooltip:'Clear search',onPressed:(){
              search.clear();setState(()=>query='');
            },icon:const Icon(Icons.close)),
            filled:true,fillColor:c.surface,
            border:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:BorderSide(color:c.outline)),
          )),
        const SizedBox(height:16),
        DecoratedBox(decoration:BoxDecoration(color:c.errorContainer,borderRadius:BorderRadius.circular(16)),
          child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Row(children:[
              DashboardMotionIcon(Icons.emergency_outlined,color:c.onErrorContainer,size:26),
              const SizedBox(width:10),
              Expanded(child:Text('Need urgent help?',style:t.titleMedium?.copyWith(color:c.onErrorContainer))),
            ]),
            const SizedBox(height:6),
            Text('For a life-threatening emergency in India, call 112. Do not wait for an app response.',
              style:t.bodySmall?.copyWith(color:c.onErrorContainer)),
            const SizedBox(height:10),
            FilledButton(key:const ValueKey('explore-emergency'),onPressed:widget.onEmergency,
              style:FilledButton.styleFrom(backgroundColor:c.error,foregroundColor:c.onError,minimumSize:const Size(48,48)),
              child:const Text('Emergency assistance',textAlign:TextAlign.center)),
          ]))),
        section(context,'Blood donation',widget.blood,featured:'private-blood'),
        section(context,'Hospital and doctor care',widget.hospital),
        section(context,'Everyday health',widget.everyday,featured:'ai'),
        if(!hasMatches) Padding(padding:const EdgeInsets.symmetric(vertical:24),child:Text(
          'No matching services. Try another search.',style:t.bodyMedium,textAlign:TextAlign.center)),
        const SizedBox(height:12),
        Text('For urgent blood needs, contact your treating hospital directly. This app does not reserve blood or provide emergency dispatch.',
          style:t.bodySmall?.copyWith(color:c.onSurfaceVariant)),
      ]);
    }));
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({required this.service,this.featured=false,this.dark=false});
  final ExploreService service;
  final bool featured,dark;
  @override Widget build(BuildContext context){
    final theme=Theme.of(context),c=theme.colorScheme,t=theme.textTheme;
    final background=dark?const Color(0xff17212b):featured?c.primaryContainer:c.surface;
    final titleColor=dark?Colors.white:featured?c.onPrimaryContainer:c.onSurface;
    final secondary=dark?const Color(0xffd8dee6):featured?c.onPrimaryContainer:c.onSurfaceVariant;
    final accent=dark?const Color(0xffffb4c8):c.primary;
    final symbol=Container(width:42,height:42,decoration:BoxDecoration(
      color:dark?const Color(0xff303b49):featured?c.surface:c.primaryContainer,borderRadius:BorderRadius.circular(12)),
      child:Center(child:DashboardMotionIcon(service.icon,size:25,color:accent)));
    final copy=Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
      if(featured) ...[
        Text(dark?'AI HEALTH ASSISTANT':'EVERY DROP MATTERS',style:t.labelSmall?.copyWith(color:accent)),
        const SizedBox(height:6),
      ],
      Text(service.title,style:(featured?t.titleMedium:t.titleSmall)?.copyWith(color:titleColor)),
      const SizedBox(height:5),
      Text(service.description,style:t.bodySmall?.copyWith(color:secondary)),
    ]);
    return Semantics(button:true,child:Material(
      color:background,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16),side:BorderSide(color:c.outlineVariant)),
      clipBehavior:Clip.antiAlias,
      child:InkWell(key:ValueKey('explore-${service.id}'),onTap:(){
        FocusManager.instance.primaryFocus?.unfocus();
        service.onTap();
      },child:Padding(padding:const EdgeInsets.all(13),child:featured
        ? Row(children:[Expanded(child:copy),const SizedBox(width:12),symbol])
        : Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[symbol,const Spacer(),Icon(Icons.chevron_right,size:18,color:accent)]),
          const SizedBox(height:10),copy,
        ]))),
    ));
  }
}
