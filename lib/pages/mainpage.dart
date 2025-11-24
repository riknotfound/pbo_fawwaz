import 'package:apiflutter/pages/homepage.dart';
import 'package:apiflutter/pages/productpage.dart';
import 'package:apiflutter/pages/profilpage.dart';
import 'package:flutter/material.dart';

class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  int _currentindex = 0;

  final List<Widget> _pages = const [
    HomePage(),
    ProductPage(),
    ProfilPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _pages[_currentindex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentindex,
        selectedItemColor: Colors.blue,
        unselectedItemColor: Colors.grey,
        onTap: (index){
          setState(() {
            _currentindex = index;
          });
        },
        items: const[
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Beranda' 
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.add_box),
            label: 'Produk'
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person),
            label: 'Profil'
          )
        ],
      ),
    );
  }
}