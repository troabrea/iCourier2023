part of 'courier_bloc.dart';

abstract class CourierState extends Equatable {
  const CourierState();
}

class CourierIsBusyState extends CourierState {
  @override
  // AppCenter.track
  List<Object> get props => [];
}

/// Keeps the login surface in place while the credentials are verified.
class CourierIsSubmittingState extends CourierState {
  const CourierIsSubmittingState(this.registerUrl);

  final String registerUrl;

  @override
  List<Object> get props => [registerUrl];
}

class CourierIsErrorState extends CourierState {
  @override
  // AppCenter.track
  List<Object> get props => [];
}

class CourierIsLoggedState extends CourierState {
  const CourierIsLoggedState();
  @override
  // AppCenter.track
  List<Object> get props => [];
}

/// Why the last login attempt did not sign the user in.
enum LoginFailure {
  invalidCredentials('credenciales_invalidas'),
  serviceUnavailable('servicio_no_disponible');

  const LoginFailure(this.messageKey);

  final String messageKey;
}

class CourierIsNotLoggedState extends CourierState {
  final LoginFailure? failure;
  final String registerUrl;
  const CourierIsNotLoggedState(this.failure, this.registerUrl);

  @override
  // AppCenter.track
  List<Object?> get props => [failure];
}
