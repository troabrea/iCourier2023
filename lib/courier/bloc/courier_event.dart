part of 'courier_bloc.dart';

abstract class CourierEvent extends Equatable {
  const CourierEvent();
}

class CheckLoggedEvent extends CourierEvent {
  @override
  // AppCenter.track
  List<Object?> get props => [];
}

class TryLoginEvent extends CourierEvent {
  final String usuario;
  final String clave;
  const TryLoginEvent(this.usuario, this.clave);
  @override
  // AppCenter.track
  List<Object?> get props => [];
}

class UserDidLoginEvent extends CourierEvent {
  final String usuario;
  final String sucursal;
  final String sessionId;
  final String nombre;
  final bool forceRefresh;
  const UserDidLoginEvent(
      this.usuario, this.sessionId, this.sucursal, this.nombre,
      {this.forceRefresh = false});
  @override
  // AppCenter.track
  List<Object?> get props => [usuario];
}

class LogoutEvent extends CourierEvent {
  @override
  // AppCenter.track
  List<Object?> get props => [];
}

/// The stored session was rejected and already cleared by the service.
class SessionEndedEvent extends CourierEvent {
  @override
  List<Object?> get props => [];
}
