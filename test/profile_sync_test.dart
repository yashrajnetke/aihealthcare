import 'package:aihealthcare/profile_sync.dart';
import 'package:flutter_test/flutter_test.dart';
ProfileValues values(String name,String city,[String group='O+']) =>
  ProfileValues({'displayName':name,'city':city,'bloodGroup':group});
void main(){
  test('only edited profile fields are sent; remote unrelated edits survive',(){
    final base=values('Patient','Pune');
    expect(base.changesAgainst(values('Patient','Mumbai'),values('New name','Pune')),{'displayName':'New name'});
  });
  test('same-field concurrent change is never silently overwritten',(){
    final base=values('Patient','Pune');
    expect(()=>base.changesAgainst(values('Patient','Mumbai'),values('Patient','Nagpur')),throwsA(isA<ProfileConflict>()));
  });
  test('same desired value already saved is safe and does not write twice',(){
    final base=values('Patient','Pune');
    expect(base.changesAgainst(values('Patient','Mumbai'),values('Patient','Mumbai')),isEmpty);
  });
  test('unchanged draft does not overwrite remote data',(){
    final base=values('Patient','Pune');
    expect(base.changesAgainst(values('Other','Mumbai','A+'),base),isEmpty);
    expect(base.matchesDraft(' Patient ','Pune','O+'),isTrue);
    expect(base.matchesDraft('Other','Pune','O+'),isFalse);
  });
  test('invalid stored blood group remains unset and never inferred',(){
    final base=ProfileValues({'displayName':'Patient','city':'Pune','bloodGroup':'unknown'});
    expect(base.group,isNull);
    expect(base.changesAgainst(base,values('Patient','Pune')),{'bloodGroup':'O+'});
  });
}
